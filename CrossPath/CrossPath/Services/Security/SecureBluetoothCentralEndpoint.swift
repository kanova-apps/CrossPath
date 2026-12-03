import Foundation
@preconcurrency import CoreBluetooth

/// One endpoint per connected peripheral. Owner forwards delegate callbacks,
/// supplies a verified peer binding and disconnects on failure or close.
@MainActor final class SecureBluetoothCentralEndpoint {
    static let uuid = CBUUID(string: "A7E10004-8B21-4C11-9A30-112233445566")
    enum Failure: Error { case invalidState, invalidCharacteristic, timeout, queueLimit }
    private enum State { case idle, subscribing, active, closed }
    private var state = State.idle
    private let peripheral: CBPeripheral
    private let characteristic: CBCharacteristic
    private let link: SecureBluetoothLink
    private let localProfileData: () -> Data?
    private var sentInitialProfile = false
    private let onPlaintext: (Data) -> Void
    private let onConnection: (ConnectionMessage) -> Void
    private let onContact: (ContactExchange) -> Void
    private let onChat: (BluetoothChatMessage) -> Void
    private let onFailure: (Error) -> Void
    private var queue: [Data] = []
    private var writing = false
    private var timeout: Task<Void, Never>?
    private var lifetime: Task<Void, Never>?
    private let maximumQueuedFrames = 128

    init(peripheral: CBPeripheral, characteristic: CBCharacteristic,
         link: SecureBluetoothLink, localProfileData: @escaping () -> Data?, onPlaintext: @escaping (Data) -> Void,
         onConnection: @escaping (ConnectionMessage) -> Void = { _ in },
         onContact: @escaping (ContactExchange) -> Void = { _ in },
         onChat: @escaping (BluetoothChatMessage) -> Void = { _ in },
         onFailure: @escaping (Error) -> Void) {
        self.peripheral = peripheral; self.characteristic = characteristic
        self.localProfileData = localProfileData
        self.onConnection = onConnection
        self.onContact = onContact
        self.onChat = onChat
        self.link = link; self.onPlaintext = onPlaintext; self.onFailure = onFailure
    }

    func start() {
        guard state == .idle, peripheral.state == .connected,
              characteristic.uuid == Self.uuid,
              characteristic.properties.contains(.write),
              characteristic.properties.contains(.notify) else {
            fail(Failure.invalidCharacteristic); return
        }
        state = .subscribing
        armTimeout()
        lifetime = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(300)) } catch { return }
            self?.fail(Failure.timeout)
        }
        peripheral.setNotifyValue(true, for: characteristic)
    }

    func didUpdateNotificationState(_ peripheral: CBPeripheral, characteristic: CBCharacteristic, error: Error?) {
        guard matches(peripheral, characteristic), state != .closed else { return }
        if let error { fail(error); return }
        guard state == .subscribing, characteristic.isNotifying else { fail(Failure.invalidState); return }
        cancelTimeout()
        state = .active
        do { try enqueue(link.start()) } catch { fail(error) }
    }

    func didUpdateValue(_ peripheral: CBPeripheral, characteristic: CBCharacteristic, error: Error?) {
        guard matches(peripheral, characteristic), state != .closed else { return }
        if let error { fail(error); return }
        guard state == .active, let data = characteristic.value else { fail(Failure.invalidState); return }
        do {
            let result = try link.receive(data)
            try enqueue(result.replyFrames)
            if link.isEstablished && !sentInitialProfile {
                guard let profile = localProfileData() else { throw Failure.invalidState }
                try enqueue(link.sealProfileData(profile))
                sentInitialProfile = true
            }
            if let plaintext = result.plaintext { onPlaintext(plaintext) }
            if let message = result.connection { onConnection(message) }
            if let contact = result.contact { onContact(contact) }
            if let chat = result.chat { onChat(chat) }
        } catch { fail(error) }
    }

    func didWriteValue(_ peripheral: CBPeripheral, characteristic: CBCharacteristic, error: Error?) {
        guard matches(peripheral, characteristic), state != .closed else { return }
        if let error { fail(error); return }
        guard state == .active, writing else { fail(Failure.invalidState); return }
        cancelTimeout()
        writing = false
        pump()
    }

    var canSendConnection: Bool {
        state == .active && link.isEstablished && !link.isExpired && !writing && queue.isEmpty
    }
    // Queue acceptance only; application ACK remains the delivery evidence.
    func sendConnection(_ message: ConnectionMessage) throws {
        guard canSendConnection else { throw Failure.invalidState }
        do { try enqueue(link.sealConnection(message)) } catch { fail(error); throw error }
    }
    func sendContact(_ contact: ContactExchange) throws {
        guard canSendConnection else { throw Failure.invalidState }
        do { try enqueue(link.sealContact(contact)) } catch { fail(error); throw error }
    }
    func sendChat(_ message: BluetoothChatMessage) throws {
        guard canSendConnection else { throw Failure.invalidState }
        _ = try message.encode()
        do { try enqueue(link.sealChat(message)) } catch { fail(error); throw error }
    }
    var peerID: UUID { link.peerID }
    var isExpired: Bool { link.isExpired }
    func refreshProfile(_ data: Data) {
        guard state == .active, link.isEstablished, !writing, queue.isEmpty else { return }
        sendProfileData(data)
    }

    /// Call only after handshake confirmation has been processed by the link.
    func sendProfileData(_ data: Data) {
        guard state == .active else { fail(Failure.invalidState); return }
        do { try enqueue(link.sealProfileData(data)) } catch { fail(error) }
    }

    private func matches(_ peripheral: CBPeripheral, _ characteristic: CBCharacteristic) -> Bool {
        self.peripheral === peripheral && self.characteristic === characteristic
    }
    private func enqueue(_ frames: [Data]) throws {
        let limit = peripheral.maximumWriteValueLength(for: .withResponse)
        guard queue.count + frames.count <= maximumQueuedFrames,
              frames.allSatisfy({ !$0.isEmpty && $0.count <= limit }) else { throw Failure.queueLimit }
        queue.append(contentsOf: frames)
        pump()
    }
    private func pump() {
        guard state == .active, !writing, !queue.isEmpty else { return }
        guard peripheral.state == .connected else { fail(Failure.invalidState); return }
        writing = true
        let frame = queue.removeFirst()
        armTimeout()
        peripheral.writeValue(frame, for: characteristic, type: .withResponse)
    }
    private func armTimeout() {
        cancelTimeout()
        timeout = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(15)) } catch { return }
            self?.fail(Failure.timeout)
        }
    }
    private func cancelTimeout() { timeout?.cancel(); timeout = nil }
    private func fail(_ error: Error) {
        guard state != .closed else { return }
        close()
        onFailure(error)
    }
    func close() {
        guard state != .closed else { return }
        state = .closed
        cancelTimeout(); lifetime?.cancel(); lifetime = nil
        queue.removeAll(); writing = false
        link.close()
        if peripheral.state == .connected { peripheral.setNotifyValue(false, for: characteristic) }
    }
}
