import Foundation
import Network

/// One exchange per TCP connection. First contact is explicitly opt-in and proves key possession only.
@MainActor
final class LocalNetworkSecureProfileExchange {
    enum Failure: Error { case unavailable, invalidFrame, wrongIdentity, alreadyUsed }
    private let connection: NWConnection
    private let identity: DeviceIdentityService
    private let trust: TrustedPeerStore
    private var used = false
    private var cancelled = false

    init(connection: NWConnection, identity: DeviceIdentityService, trust: TrustedPeerStore) {
        self.connection = connection
        self.identity = identity
        self.trust = trust
    }

    func cancel() { cancelled = true; connection.cancel() }

    /// Pass a live visibility/blocking check and a freshly filtered profile closure.
    /// Both endpoints must agree on IDs and opposite initiator roles before calling.
    func exchange(localID: UUID, peerID: UUID, initiator: Bool, connectionAlreadyStarted: Bool = false,
                  firstContactKey: Data? = nil,
                  allowed: @escaping @MainActor () -> Bool,
                  sharedProfile: @escaping @MainActor () -> UserProfile?,
                  chatExchange: (@MainActor (SecureSession) async throws -> Void)? = nil) async throws -> UserProfile {
        guard !used else { throw Failure.alreadyUsed }
        used = true
        defer { cancel() }
        guard !cancelled, allowed(), localID != peerID,
              let key = firstContactKey ?? trust.independentlyVerifiedKey(for: peerID),
              key.count == 32,
              keyAllowed(peerID: peerID, key: key, firstContact: firstContactKey != nil) else { throw Failure.unavailable }
        let handshake = try SecureHandshakeService(local: localID, remote: peerID,
            verifiedRemoteKey: key, identity: identity, initiator: initiator)
        defer { handshake.abort() }
        let timer = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(30)) } catch { return }
            self?.cancel()
        }
        defer { timer.cancel() }
        return try await withTaskCancellationHandler {
            if !connectionAlreadyStarted { connection.start(queue: .main) }
            let session: SecureSession
            if initiator {
                try await send(handshake.start())
                let response = try await receive()
                try await send(handshake.finish(response: response))
                session = try handshake.complete(confirmation: await receive())
            } else {
                let hello = try await receive()
                try await send(handshake.respond(to: hello))
                let finished = try await receive()
                let result = try handshake.confirm(finished: finished)
                session = result.session
                try await send(result.packet)
            }
            defer { session.close() }
            let codec = BluetoothProfileCodec()
            @MainActor
            func localPacket() throws -> Data {
                guard !cancelled, allowed(), keyAllowed(peerID: peerID, key: key, firstContact: firstContactKey != nil),
                      let profile = sharedProfile(), profile.id == localID else { throw Failure.unavailable }
                return try session.seal(codec.encode(profile))
            }
            @MainActor
            func decode(_ packet: Data) throws -> UserProfile {
                guard !cancelled, allowed(), keyAllowed(peerID: peerID, key: key, firstContact: firstContactKey != nil) else { throw Failure.unavailable }
                let profile = try codec.decode(session.open(packet))
                guard profile.id == peerID else { throw Failure.wrongIdentity }
                return profile
            }
            if initiator {
                try await send(localPacket())
                let remote = try decode(await receive())
                if let chatExchange { try? await chatExchange(session) }
                return remote
            } else {
                let remote = try decode(await receive())
                try await send(localPacket())
                guard !cancelled, allowed() else { throw Failure.unavailable }
                if let chatExchange { try? await chatExchange(session) }
                return remote
            }
        } onCancel: { [weak self] in
            Task { @MainActor [weak self] in self?.cancel() }
        }
    }

    private func keyAllowed(peerID: UUID, key: Data, firstContact: Bool) -> Bool {
        if !firstContact { return trust.independentlyVerifiedKey(for: peerID) == key }
        return trust.identity(for: peerID).map { $0.publicKey == key } ?? true
    }

    func send(_ payload: Data) async throws {
        guard !cancelled, !Task.isCancelled, (1...548).contains(payload.count) else { throw Failure.invalidFrame }
        let n = payload.count
        let frame = Data([UInt8(n >> 8), UInt8(n & 255)]) + payload
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            connection.send(content: frame, completion: .contentProcessed { error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume() }
            })
        }
    }

    func receive() async throws -> Data {
        let header = try await readExactly(2)
        let count = header.reduce(0) { ($0 << 8) | Int($1) }
        guard (1...548).contains(count) else { throw Failure.invalidFrame }
        return try await readExactly(count)
    }

    private func readExactly(_ count: Int) async throws -> Data {
        guard !cancelled, !Task.isCancelled else { throw Failure.unavailable }
        return try await withCheckedThrowingContinuation { continuation in
            connection.receive(minimumIncompleteLength: count, maximumLength: count) { data, _, _, error in
                if let error { continuation.resume(throwing: error) }
                else if let data, data.count == count { continuation.resume(returning: data) }
                else { continuation.resume(throwing: Failure.invalidFrame) }
            }
        }
    }
}
