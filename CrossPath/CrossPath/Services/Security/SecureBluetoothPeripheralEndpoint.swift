import Foundation
@preconcurrency import CoreBluetooth

/// Peripheral-side adapter. The owner must supply a link bound to an independently
/// authenticated peer, route subscription/write callbacks, and call reset on stop.
@MainActor final class SecureBluetoothPeripheralEndpoint {
    static let uuid = CBUUID(string: "A7E10004-8B21-4C11-9A30-112233445566")
    let characteristic = CBMutableCharacteristic(type: uuid, properties: [.write, .notify], value: nil, permissions: [.writeable])
    private struct Entry {
        let central: CBCentral
        let link: SecureBluetoothLink
        var pending: [Data] = []
        var sentInitialProfile = false
    }
    private var entries: [UUID: Entry] = [:]
    private let maximumPeers = 16
    private let maximumQueuedFrames = 128
    func bind(_ central: CBCentral, link: SecureBluetoothLink) -> Bool {
        guard entries[central.identifier] == nil, entries.count < maximumPeers else { return false }
        entries[central.identifier] = Entry(central: central, link: link)
        return true
    }
    func receive(_ requests: [CBATTRequest], manager: CBPeripheralManager, localProfileData: () -> Data?, onConnection: (UUID, ConnectionMessage) -> Void = { _, _ in }, onContact: (UUID, ContactExchange) -> Void = { _, _ in }, onChat: (UUID, BluetoothChatMessage) -> Void = { _, _ in }, onPlaintext: (UUID, Data) -> Void) {
        guard let request = requests.first else { return }
        let id = request.central.identifier
        guard requests.count == 1, request.characteristic.uuid == Self.uuid,
              request.offset == 0, let data = request.value, var entry = entries[id] else {
            manager.respond(to: request, withResult: .requestNotSupported); return
        }
        do {
            let result = try entry.link.receive(data)
            var replies = result.replyFrames
            if entry.link.isEstablished && !entry.sentInitialProfile {
                guard let profile = localProfileData() else { throw SecureBluetoothLink.Failure.invalidState }
                replies += try entry.link.sealProfileData(profile)
                entry.sentInitialProfile = true
            }
            guard entry.pending.count + replies.count <= maximumQueuedFrames,
                  replies.allSatisfy({ $0.count <= entry.central.maximumUpdateValueLength }) else {
                throw SecureBluetoothLink.Failure.invalidState
            }
            entry.pending.append(contentsOf: replies)
            entries[id] = entry
            manager.respond(to: request, withResult: .success)
            flush(manager)
            if let plaintext = result.plaintext { onPlaintext(id, plaintext) }
            if let message = result.connection { onConnection(entry.link.peerID, message) }
            if let contact = result.contact { onContact(entry.link.peerID, contact) }
            if let chat = result.chat { onChat(entry.link.peerID, chat) }
        } catch {
            unbind(id)
            manager.respond(to: request, withResult: .unlikelyError)
        }
    }
    func prune(isBlocked: (UUID) -> Bool) {
        for id in Array(entries.keys) {
            guard let entry = entries[id] else { continue }
            if entry.link.isExpired || isBlocked(entry.link.peerID) { unbind(id) }
        }
    }
    func refreshProfiles(_ data: Data, manager: CBPeripheralManager) {
        for id in Array(entries.keys) {
            guard var entry = entries[id], entry.link.isEstablished, entry.pending.isEmpty else { continue }
            do {
                let frames = try entry.link.sealProfileData(data)
                guard frames.count <= maximumQueuedFrames,
                      frames.allSatisfy({ $0.count <= entry.central.maximumUpdateValueLength }) else {
                    throw SecureBluetoothLink.Failure.invalidState
                }
                entry.pending = frames
                entries[id] = entry
            } catch { unbind(id) }
        }
        flush(manager)
    }
    func flush(_ manager: CBPeripheralManager) {
        for id in Array(entries.keys) {
            while var entry = entries[id], let frame = entry.pending.first {
                guard manager.updateValue(frame, for: characteristic, onSubscribedCentrals: [entry.central]) else { return }
                entry.pending.removeFirst()
                entries[id] = entry
            }
        }
    }
    func unbind(_ id: UUID) { entries.removeValue(forKey: id)?.link.close() }
    func reset() { for id in Array(entries.keys) { unbind(id) } }
}
