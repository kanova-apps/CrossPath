import Foundation

@MainActor
struct ConnectionMessageStore {
    let persistence: ConnectionPersistenceStore
    var pendingMessages: [PendingConnectionMessage] { persistence.state.pendingMessages }
    func readyMessages(at date: Date = .now) -> [PendingConnectionMessage] {
        pendingMessages.filter { $0.canAttempt(at: date) }.sorted {
            if $0.nextAttemptAt != $1.nextAttemptAt { return $0.nextAttemptAt < $1.nextAttemptAt }
            return $0.id.uuidString < $1.id.uuidString
        }
    }
    func processedMessage(id: UUID) -> ConnectionMessage? {
        persistence.state.processedMessages.first { $0.id == id }
    }
    func enqueue(_ item: PendingConnectionMessage) throws {
        try persistence.transaction { state in
            if let existing = state.pendingMessages.first(where: { $0.id == item.id }) {
                guard existing.message == item.message else { throw ConnectionPersistenceStore.StorageError.invalidState }
                return
            }
            state.pendingMessages.append(item)
        }
    }
    func recordAttempt(id: UUID, at date: Date = .now) throws {
        try persistence.transaction { state in
            guard let index = state.pendingMessages.firstIndex(where: { $0.id == id }), state.pendingMessages[index].canAttempt(at: date) else { throw ConnectionPersistenceStore.StorageError.invalidState }
            state.pendingMessages[index].recordAttempt(at: date)
        }
    }
    // Call only after the service validates the acknowledgment or transport result.
    func remove(id: UUID) throws {
        try persistence.transaction { $0.pendingMessages.removeAll { $0.id == id } }
    }
}
