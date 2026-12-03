import Foundation

@MainActor
final class BluetoothChatStore {
    enum Failure: Error { case invalidEntry, conflict, capacity, invalidStorage, invalidTransition }
    private struct Snapshot: Codable {
        var version = 1
        let localProfileID: UUID
        var entries: [BluetoothChatEntry] = []
        var readIDs: Set<UUID>? = nil
        var deletedIDs: Set<UUID>? = nil
    }
    private var snapshot: Snapshot
    private let fileURL: URL
    private static let limit = 10_000
    private static let maxFileBytes = 16 * 1024 * 1024

    init(localProfileID: UUID, directory: URL? = nil) throws {
        let root = try directory ?? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true).appendingPathComponent("CrossPath/Chats", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        fileURL = root.appendingPathComponent(localProfileID.uuidString).appendingPathExtension("json")
        do {
            let data = try Data(contentsOf: fileURL)
            guard data.count <= Self.maxFileBytes else { throw Failure.invalidStorage }
            let loaded = try JSONDecoder().decode(Snapshot.self, from: data)
            guard loaded.localProfileID == localProfileID, Self.valid(loaded) else { throw Failure.invalidStorage }
            snapshot = loaded
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            snapshot = Snapshot(localProfileID: localProfileID)
        }
    }

    private static func valid(_ value: Snapshot) -> Bool {
        value.version == 1 && (value.deletedIDs?.count ?? 0) <= 100_000 && (value.deletedIDs ?? []).isDisjoint(with: Set(value.entries.map(\.id))) && value.entries.count <= limit && Set(value.entries.map(\.id)).count == value.entries.count && value.entries.allSatisfy { entry in
            let m = entry.message
            return m.kind == .text && m.isValid &&
                ((try? JSONEncoder().encode(m).count) ?? Int.max) <= BluetoothChatMessage.maximumWireBytes &&
                ((m.senderID == value.localProfileID && entry.status != .received) ||
                 (m.recipientID == value.localProfileID && entry.status == .received))
        }
    }

    private func commit(_ candidate: Snapshot) throws {
        guard Self.valid(candidate) else { throw Failure.invalidStorage }
        let data = try JSONEncoder().encode(candidate)
        guard data.count <= Self.maxFileBytes else { throw Failure.capacity }
        #if os(iOS)
        try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
        #else
        try data.write(to: fileURL, options: .atomic)
        #endif
        snapshot = candidate
    }

    func entries(in conversation: BluetoothChatConversation) -> [BluetoothChatEntry] {
        guard conversation.localProfileID == snapshot.localProfileID else { return [] }
        return snapshot.entries.filter { conversation.contains($0.message) }.sorted {
            if $0.message.createdAt == $1.message.createdAt { return $0.id.uuidString < $1.id.uuidString }
            return $0.message.createdAt < $1.message.createdAt
        }
    }

    /// Only outgoing entries requiring delivery; no history scan per connection.
    func pendingDeliveryEntries() -> [BluetoothChatEntry] {
        snapshot.entries.filter {
            $0.status == .queued || $0.status == .awaitingAcknowledgment
        }.sorted {
            if $0.message.createdAt == $1.message.createdAt { return $0.id.uuidString < $1.id.uuidString }
            return $0.message.createdAt < $1.message.createdAt
        }
    }

    /// Caller must verify current connection, authenticated sender and block policy.
    /// Returns false for an identical replay; conflicting IDs are rejected.
    @discardableResult
    func insert(_ message: BluetoothChatMessage, in conversation: BluetoothChatConversation) throws -> Bool {
        guard conversation.localProfileID == snapshot.localProfileID, conversation.contains(message), message.kind == .text else { throw Failure.invalidEntry }
        _ = try message.encode()
        if snapshot.deletedIDs?.contains(message.id) == true { throw Failure.invalidEntry }
        if let existing = snapshot.entries.first(where: { $0.id == message.id }) {
            guard existing.message == message else { throw Failure.conflict }
            return false
        }
        guard snapshot.entries.count < Self.limit else { throw Failure.capacity }
        var candidate = snapshot
        candidate.entries.append(BluetoothChatEntry(message: message, status: message.senderID == snapshot.localProfileID ? .queued : .received))
        try commit(candidate)
        return true
    }

    func updateStatus(_ status: BluetoothChatDeliveryStatus, messageID: UUID) throws {
        guard let index = snapshot.entries.firstIndex(where: { $0.id == messageID }) else { throw Failure.invalidEntry }
        let old = snapshot.entries[index].status
        if old == status { return }
        switch (old, status) {
        case (.queued, .awaitingAcknowledgment), (.queued, .failed), (.awaitingAcknowledgment, .queued), (.awaitingAcknowledgment, .failed), (.failed, .queued): break
        default: throw Failure.invalidTransition
        }
        var candidate = snapshot
        candidate.entries[index].status = status
        try commit(candidate)
    }

    /// Caller must authenticate the acknowledgment sender before invoking.
    func acknowledge(_ acknowledgment: BluetoothChatMessage) throws {
        guard let index = snapshot.entries.firstIndex(where: { acknowledgment.matchesAcknowledgment($0.message) && $0.message.senderID == snapshot.localProfileID }) else { throw Failure.invalidEntry }
        if snapshot.entries[index].status == .delivered { return }
        var candidate = snapshot
        candidate.entries[index].status = .delivered
        try commit(candidate)
    }

    func unreadCount(in conversation: BluetoothChatConversation) -> Int {
        entries(in: conversation).filter { $0.status == .received && !(snapshot.readIDs ?? []).contains($0.id) }.count
    }
    func markRead(in conversation: BluetoothChatConversation) throws {
        let ids = Set(entries(in: conversation).filter { $0.status == .received }.map(\.id))
        let old = snapshot.readIDs ?? []
        guard !ids.isSubset(of: old) else { return }
        var candidate = snapshot
        candidate.readIDs = old.union(ids)
        try commit(candidate)
    }

    func deleteConversation(_ conversation: BluetoothChatConversation) throws {
        guard conversation.localProfileID == snapshot.localProfileID else { throw Failure.invalidEntry }
        var candidate = snapshot
        let removed = candidate.entries.filter { conversation.contains($0.message) }
        candidate.deletedIDs = (candidate.deletedIDs ?? []).union(removed.map(\.id))
        candidate.entries.removeAll { conversation.contains($0.message) }
        candidate.readIDs = candidate.readIDs?.intersection(Set(candidate.entries.map(\.id)))
        try commit(candidate)
    }

    func deletePeer(_ peer: UUID) throws {
        var candidate = snapshot
        let removed = candidate.entries.filter { $0.message.senderID == peer || $0.message.recipientID == peer }
        candidate.deletedIDs = (candidate.deletedIDs ?? []).union(removed.map(\.id))
        candidate.entries.removeAll { $0.message.senderID == peer || $0.message.recipientID == peer }
        candidate.readIDs = candidate.readIDs?.intersection(Set(candidate.entries.map(\.id)))
        try commit(candidate)
    }

    func clear() throws { try commit(Snapshot(localProfileID: snapshot.localProfileID)) }
}
