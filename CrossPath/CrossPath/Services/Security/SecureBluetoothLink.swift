import Foundation

/// One instance per physical BLE link. The caller must bind the remote profile
/// ID to the link, supply independently verified keys to the coordinator,
/// and close the link on disconnect, timeout, blocking or any failed write.
@MainActor final class SecureBluetoothLink {
    enum Failure: Error { case invalidState, closed }
    private enum State { case idle, negotiating, established, closed }
    private var state = State.idle
    private let peer: UUID
    private let transportID: UUID
    private let coordinator: SecureSessionCoordinator
    private let assembler = SecureBluetoothAssembler()
    private let framer = SecureBluetoothFramer()
    private var transferID: UInt16 = 0
    private let maximumFrameSize: Int
    private let initiator: Bool
    private let onAuthenticated: () throws -> Void
    private var deadline = ContinuousClock.now.advanced(by: .seconds(30))

    var isEstablished: Bool { state == .established }
    var isExpired: Bool { state == .closed || ContinuousClock.now >= deadline }
    var peerID: UUID { peer }

    func validateProfileData(_ data: Data) throws -> UserProfile {
        try Self.validateProfileData(data, expectedID: peer)
    }

    static func validateProfileData(_ data: Data, expectedID: UUID) throws -> UserProfile {
        let profile = try BluetoothProfileCodec().decode(data)
        guard profile.id == expectedID else { throw Failure.invalidState }
        return profile
    }

    struct Incoming {
        let replyFrames: [Data]
        let plaintext: Data?
        var connection: ConnectionMessage? = nil
        var contact: ContactExchange? = nil
        var chat: BluetoothChatMessage? = nil
    }

    init(peer: UUID, transportID: UUID, coordinator: SecureSessionCoordinator,
         maximumFrameSize: Int, initiator: Bool, onAuthenticated: @escaping () throws -> Void = {}) {
        self.onAuthenticated = onAuthenticated
        self.peer = peer; self.transportID = transportID
        self.coordinator = coordinator; self.maximumFrameSize = maximumFrameSize
        self.initiator = initiator
    }

    private func check() throws {
        guard state != .closed, ContinuousClock.now < deadline else {
            close(); throw Failure.closed
        }
    }
    private func frames(_ kind: SecureBluetoothPacket.Kind, _ payload: Data) throws -> [Data] {
        transferID &+= 1
        return try framer.frames(for: SecureBluetoothPacket(kind: kind, payload: payload).encode(),
                                 transferID: transferID, maximumFrameSize: maximumFrameSize)
    }
    func start() throws -> [Data] {
        do {
            try check()
            guard initiator, state == .idle else { throw Failure.invalidState }
            let result = try frames(.hello, coordinator.start(peer: peer))
            state = .negotiating
            return result
        } catch { close(); throw error }
    }
    func receive(_ frame: Data) throws -> Incoming {
        do {
            try check()
            guard let data = try assembler.receive(frame, from: transportID) else {
                return Incoming(replyFrames: [], plaintext: nil)
            }
            let packet = try SecureBluetoothPacket(data: data)
            var reply: [Data] = []
            var plaintext: Data?
            var connection: ConnectionMessage?
            var contact: ContactExchange?
            var chat: BluetoothChatMessage?
            switch packet.kind {
            case .hello:
                guard !initiator, state == .idle else { throw Failure.invalidState }
                reply = try frames(.response, coordinator.respond(peer: peer, hello: packet.payload))
                state = .negotiating
            case .response:
                guard initiator, state == .negotiating else { throw Failure.invalidState }
                reply = try frames(.finished, coordinator.finish(peer: peer, response: packet.payload))
            case .finished:
                guard !initiator, state == .negotiating else { throw Failure.invalidState }
                reply = try frames(.confirmation, coordinator.confirm(peer: peer, finished: packet.payload))
                try onAuthenticated()
                state = .established
                deadline = deadline.advanced(by: .seconds(270))
            case .confirmation:
                guard initiator, state == .negotiating else { throw Failure.invalidState }
                try coordinator.complete(peer: peer, confirmation: packet.payload)
                try onAuthenticated()
                state = .established
                deadline = deadline.advanced(by: .seconds(270))
            case .profile:
                guard state == .established else { throw Failure.invalidState }
                let decoded = try coordinator.open(packet.payload, from: peer)
                _ = try validateProfileData(decoded)
                plaintext = decoded
            case .connection:
                guard state == .established else { throw Failure.invalidState }
                let decoded = try coordinator.open(packet.payload, from: peer)
                guard decoded.first == 0x43 else { throw Failure.invalidState }
                let message = try ConnectionMessageCodec().decode(Data(decoded.dropFirst()))
                guard message.senderID == peer else { throw Failure.invalidState }
                connection = message
            case .contact:
                guard state == .established else { throw Failure.invalidState }
                let decoded = try coordinator.open(packet.payload, from: peer)
                guard decoded.first == 0x44 else { throw Failure.invalidState }
                contact = try ContactExchange.decode(Data(decoded.dropFirst()))
            case .chat:
                guard state == .established else { throw Failure.invalidState }
                let decoded = try coordinator.open(packet.payload, from: peer)
                guard decoded.first == 0x45 else { throw Failure.invalidState }
                let message = try BluetoothChatMessage.decode(Data(decoded.dropFirst()))
                guard message.senderID == peer else { throw Failure.invalidState }
                chat = message
            }
            return Incoming(replyFrames: reply, plaintext: plaintext, connection: connection, contact: contact, chat: chat)
        } catch { close(); throw error }
    }
    /// Caller must send all prior reply frames in order before calling this.
    func sealProfileData(_ data: Data) throws -> [Data] {
        do {
            try check()
            guard state == .established, !data.isEmpty else { throw Failure.invalidState }
            return try frames(.profile, coordinator.seal(data, for: peer))
        } catch { close(); throw error }
    }
    func sealConnection(_ message: ConnectionMessage) throws -> [Data] {
        do {
            try check()
            guard state == .established, message.recipientID == peer else { throw Failure.invalidState }
            let data = Data([0x43]) + (try ConnectionMessageCodec().encode(message))
            return try frames(.connection, coordinator.seal(data, for: peer))
        } catch { close(); throw error }
    }
    func sealContact(_ contact: ContactExchange) throws -> [Data] {
        do {
            try check()
            guard state == .established else { throw Failure.invalidState }
            return try frames(.contact, coordinator.seal(Data([0x44]) + (try contact.encode()), for: peer))
        } catch { close(); throw error }
    }
    func sealChat(_ message: BluetoothChatMessage) throws -> [Data] {
        try check()
        guard state == .established, message.recipientID == peer else { throw Failure.invalidState }
        let data = Data([0x45]) + (try message.encode())
        do { return try frames(.chat, coordinator.seal(data, for: peer)) }
        catch { close(); throw error }
    }
    func close() {
        guard state != .closed else { return }
        state = .closed
        assembler.reset()
        coordinator.invalidate(peer)
    }
}
