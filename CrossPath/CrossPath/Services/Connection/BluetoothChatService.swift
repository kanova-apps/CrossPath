import Foundation

@MainActor
final class BluetoothChatService {
    private let store: BluetoothChatStore
    private let localID: UUID
    private let connections: () -> [Connection]
    private let authorized: (UUID, UUID) -> Bool
    private let ready: (UUID, UUID) -> Bool
    private let send: (BluetoothChatMessage) throws -> Void
    private let changed: () -> Void
    private let report: (Error) -> Void
    private let incoming: (BluetoothChatMessage) -> Void
    private var attempts: [UUID: Int] = [:]
    private var deadlines: [UUID: ContinuousClock.Instant] = [:]
    private var task: Task<Void, Never>?

    init(localID: UUID, store: BluetoothChatStore, connections: @escaping () -> [Connection],
         authorized: @escaping (UUID, UUID) -> Bool, ready: @escaping (UUID, UUID) -> Bool,
         send: @escaping (BluetoothChatMessage) throws -> Void, changed: @escaping () -> Void,
         report: @escaping (Error) -> Void, incoming: @escaping (BluetoothChatMessage) -> Void = { _ in }) {
        self.localID = localID; self.store = store; self.connections = connections
        self.authorized = authorized; self.ready = ready; self.send = send
        self.changed = changed; self.report = report; self.incoming = incoming
    }
    private func conversation(_ peer: UUID, _ request: UUID) -> BluetoothChatConversation? {
        guard authorized(peer, request), let c = connections().first(where: {
            $0.localProfileID == localID && $0.remoteProfileID == peer && $0.requestID == request
        }) else { return nil }
        return BluetoothChatConversation(connection: c)
    }
    func entries(peer: UUID, request: UUID) -> [BluetoothChatEntry] {
        guard let c = conversation(peer, request) else { return [] }
        return store.entries(in: c)
    }
    @discardableResult
    func enqueue(_ text: String, peer: UUID, request: UUID) throws -> UUID {
        guard let c = conversation(peer, request) else { throw ConnectionTransportError.peerUnavailable }
        guard ContentModerationService.allows(text) else { throw ContentModerationError.objectionableContent }
        let m = BluetoothChatMessage(requestID: request, senderID: localID, recipientID: peer, text: text)
        try store.insert(m, in: c); changed(); return m.id
    }
    func unreadCount(peer: UUID, request: UUID) -> Int {
        guard let c = conversation(peer, request) else { return 0 }
        return store.unreadCount(in: c)
    }
    func markRead(peer: UUID, request: UUID) throws {
        guard let c = conversation(peer, request) else { return }
        guard store.unreadCount(in: c) > 0 else { return }
        try store.markRead(in: c); changed()
    }
    func deleteConversation(peer: UUID, request: UUID) throws {
        guard let c = conversation(peer, request) else { throw ConnectionTransportError.peerUnavailable }
        let ids = store.entries(in: c).map(\.id)
        try store.deleteConversation(c)
        for id in ids { attempts[id] = nil; deadlines[id] = nil }
        changed()
    }
    func deletePeer(_ peer: UUID) throws {
        let ids = store.pendingDeliveryEntries().filter {
            $0.message.recipientID == peer
        }.map(\.id)
        try store.deletePeer(peer)
        for id in ids { attempts[id] = nil; deadlines[id] = nil }
        changed()
    }
    func retry(_ id: UUID, peer: UUID, request: UUID) throws {
        guard entries(peer: peer, request: request).contains(where: { $0.id == id && $0.status == .failed }) else { throw BluetoothChatStore.Failure.invalidEntry }
        try store.updateStatus(.queued, messageID: id)
        attempts[id] = nil; deadlines[id] = nil; changed()
    }
    func receive(_ message: BluetoothChatMessage, peer: UUID) {
        guard message.senderID == peer, message.recipientID == localID,
              let c = conversation(peer, message.requestID), c.contains(message) else { return }
        do {
            if message.kind == .acknowledgment {
                try store.acknowledge(message)
                if let id = message.acknowledgedMessageID { attempts[id] = nil; deadlines[id] = nil }
                changed()
            } else {
                let inserted = try store.insert(message, in: c)
                if inserted { changed(); incoming(message) }
                // Acknowledge only after durable storage, including identical retries.
                if let ack = message.acknowledgment(), ready(peer, message.requestID) { try send(ack) }
            }
        } catch { report(error) }
    }
    func start() {
        guard task == nil else { return }
        task = Task { [weak self] in
            while !Task.isCancelled {
                guard self != nil else { return }
                self?.tick()
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
            }
        }
    }
    func stop() { task?.cancel(); task = nil }
    func tick() {
        let now = ContinuousClock.now
        let pending = store.pendingDeliveryEntries()
        guard !pending.isEmpty else { return }
        let activeConnections = connections()
        for entry in pending {
            let peer = entry.message.recipientID
            let request = entry.message.requestID
            guard authorized(peer, request),
                  let connection = activeConnections.first(where: {
                      $0.localProfileID == localID && $0.remoteProfileID == peer && $0.requestID == request
                  }), BluetoothChatConversation(connection: connection).contains(entry.message) else { continue }
                let id = entry.id
                guard deadlines[id].map({ $0 <= now }) ?? true else { continue }
                do {
                    if (attempts[id] ?? 0) >= 4 {
                        try store.updateStatus(.failed, messageID: id); attempts[id] = nil; deadlines[id] = nil; changed(); continue
                    }
                    guard ready(peer, request) else { continue }
                    // Persist before submission. An interrupted attempt is retried on restart.
                    try store.updateStatus(.awaitingAcknowledgment, messageID: id)
                    attempts[id, default: 0] += 1
                    deadlines[id] = now.advanced(by: .seconds(20))
                    changed()
                    try send(entry.message)
                    return // one submission per tick, allowing the BLE queue to drain
                } catch { report(error); return }
        }
    }
}
