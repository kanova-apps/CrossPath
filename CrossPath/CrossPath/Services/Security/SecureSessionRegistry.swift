import Foundation

@MainActor final class SecureSessionRegistry {
    private struct Entry {
        let session: SecureSession
        let deadline: ContinuousClock.Instant
    }
    private var entries: [UUID: Entry] = [:]
    private let capacity = 32
    func prune() {
        let now = ContinuousClock.now
        for id in entries.keys.filter({ entries[$0]!.deadline <= now }) { invalidate(id) }
    }
    func install(_ session: SecureSession, for peer: UUID, deadline: ContinuousClock.Instant) throws {
        prune()
        guard deadline > ContinuousClock.now, entries[peer] == nil, entries.count < capacity else {
            session.close(); throw SecureSessionCoordinator.Failure.unavailable
        }
        entries[peer] = Entry(session: session, deadline: deadline)
    }
    func session(for peer: UUID) -> SecureSession? { prune(); return entries[peer]?.session }
    func invalidate(_ peer: UUID) { entries.removeValue(forKey: peer)?.session.close() }
    func reset() { for entry in entries.values { entry.session.close() }; entries.removeAll() }
}
