import Foundation

/// One coordinator per local identity. Transport must bind each peer UUID to its
/// actual link and invalidate on disconnect. Keys must be independently verified.
@MainActor final class SecureSessionCoordinator {
    enum Failure: Error { case unavailable, invalidState, blocked }
    private enum Stage { case response, finished, confirmation }
    private struct Pending {
        let handshake: SecureHandshakeService
        let deadline: ContinuousClock.Instant
        var stage: Stage
    }
    private let local: UUID
    private let identity: DeviceIdentityService
    private let verifiedKey: (UUID) -> Data?
    private let isBlocked: (UUID) -> Bool
    private let registry = SecureSessionRegistry()
    private var pending: [UUID: Pending] = [:]

    init(local: UUID, identity: DeviceIdentityService,
         verifiedKey: @escaping (UUID) -> Data?, isBlocked: @escaping (UUID) -> Bool) {
        self.local = local; self.identity = identity
        self.verifiedKey = verifiedKey; self.isBlocked = isBlocked
    }
    func prune() {
        registry.prune()
        let now = ContinuousClock.now
        for peer in pending.keys.filter({ pending[$0]!.deadline <= now || isBlocked($0) }) { invalidate(peer) }
    }
    private func check(_ peer: UUID) throws {
        prune()
        guard peer != local, !isBlocked(peer) else { invalidate(peer); throw Failure.blocked }
    }
    private func create(_ peer: UUID, initiator: Bool, stage: Stage) throws -> Pending {
        try check(peer)
        guard pending[peer] == nil, registry.session(for: peer) == nil,
              pending.count < 16, let key = verifiedKey(peer) else { throw Failure.unavailable }
        let deadline = ContinuousClock.now.advanced(by: .seconds(30))
        return Pending(handshake: try SecureHandshakeService(local: local, remote: peer,
            verifiedRemoteKey: key, identity: identity, initiator: initiator), deadline: deadline, stage: stage)
    }
    func start(peer: UUID) throws -> Data {
        let attempt = try create(peer, initiator: true, stage: .response)
        let packet = try attempt.handshake.start(); pending[peer] = attempt; return packet
    }
    func respond(peer: UUID, hello: Data) throws -> Data {
        let attempt = try create(peer, initiator: false, stage: .finished)
        let packet = try attempt.handshake.respond(to: hello); pending[peer] = attempt; return packet
    }
    private func take(_ peer: UUID, stage: Stage) throws -> Pending {
        try check(peer)
        guard let attempt = pending[peer], attempt.stage == stage else { throw Failure.invalidState }
        pending.removeValue(forKey: peer)
        return attempt
    }
    func finish(peer: UUID, response: Data) throws -> Data {
        var attempt = try take(peer, stage: .response)
        let packet = try attempt.handshake.finish(response: response)
        attempt.stage = .confirmation; pending[peer] = attempt; return packet
    }
    /// Send confirmation before sending any application packets. Invalidate on send failure.
    func confirm(peer: UUID, finished: Data) throws -> Data {
        let attempt = try take(peer, stage: .finished)
        let result = try attempt.handshake.confirm(finished: finished)
        try registry.install(result.session, for: peer, deadline: attempt.deadline.advanced(by: .seconds(270)))
        return result.packet
    }
    func complete(peer: UUID, confirmation: Data) throws {
        let attempt = try take(peer, stage: .confirmation)
        let session = try attempt.handshake.complete(confirmation: confirmation)
        try registry.install(session, for: peer, deadline: attempt.deadline.advanced(by: .seconds(270)))
    }
    func seal(_ data: Data, for peer: UUID) throws -> Data {
        try check(peer)
        guard let session = registry.session(for: peer) else { throw Failure.unavailable }
        do { return try session.seal(data) } catch { invalidate(peer); throw error }
    }
    func open(_ data: Data, from peer: UUID) throws -> Data {
        try check(peer)
        guard let session = registry.session(for: peer) else { throw Failure.unavailable }
        do { return try session.open(data) } catch { invalidate(peer); throw error }
    }
    func invalidate(_ peer: UUID) { pending.removeValue(forKey: peer)?.handshake.abort(); registry.invalidate(peer) }
    func reset() { for attempt in pending.values { attempt.handshake.abort() }; pending.removeAll(); registry.reset() }
}
