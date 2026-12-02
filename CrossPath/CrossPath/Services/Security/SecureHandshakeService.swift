import Foundation
import CryptoKit

/// One instance per attempt. Requires an independently verified remote signing key.
@MainActor final class SecureHandshakeService {
    enum Failure: Error { case invalidState, invalidMessage, invalidSignature, expired }
    private enum State { case initial, helloSent, responseSent, finishSent, complete, failed }
    private var state = State.initial
    private let local: UUID
    private let remote: UUID
    private let remoteKey: Curve25519.Signing.PublicKey
    private let identity: DeviceIdentityService
    private let initiator: Bool
    private var ephemeral: Curve25519.KeyAgreement.PrivateKey? = .init()
    private let deadline = ContinuousClock.now.advanced(by: .seconds(30))
    private var transcript = Data()
    private var session: SecureSession?
    private static let domain = Data("CrossPath.handshake.v1\u{0}".utf8)

    init(local: UUID, remote: UUID, verifiedRemoteKey: Data,
         identity: DeviceIdentityService, initiator: Bool) throws {
        guard local != remote, verifiedRemoteKey.count == 32 else { throw Failure.invalidMessage }
        self.local = local; self.remote = remote; self.identity = identity; self.initiator = initiator
        remoteKey = try .init(rawRepresentation: verifiedRemoteKey)
    }
    private func context(_ type: UInt8) -> Data {
        let a = initiator ? local : remote
        let b = initiator ? remote : local
        return Self.domain + Data([type]) + Data(a.uuidString.utf8) + Data(b.uuidString.utf8)
    }
    private func run<T>(_ expected: State, _ body: () throws -> T) throws -> T {
        do {
            guard state == expected else { throw Failure.invalidState }
            guard ContinuousClock.now < deadline else { throw Failure.expired }
            return try body()
        } catch { abort(); throw error }
    }
    func abort() { state = .failed; ephemeral = nil; session?.close(); session = nil; transcript = Data() }
    private func hello(_ type: UInt8) throws -> Data {
        guard let ephemeral else { throw Failure.invalidState }
        let key = ephemeral.publicKey.rawRepresentation
        let signature = try identity.sign(context(type) + transcript + key, for: local)
        return key + signature
    }
    private func verify(_ packet: Data, type: UInt8) throws -> Curve25519.KeyAgreement.PublicKey {
        guard packet.count == 96 else { throw Failure.invalidMessage }
        let key = Data(packet.prefix(32))
        guard remoteKey.isValidSignature(Data(packet.suffix(64)), for: context(type) + transcript + key) else { throw Failure.invalidSignature }
        return try .init(rawRepresentation: key)
    }
    private func derive(_ peer: Curve25519.KeyAgreement.PublicKey) throws {
        guard let ephemeral else { throw Failure.invalidState }
        session = try SecureSession(sharedSecret: ephemeral.sharedSecretFromKeyAgreement(with: peer), authenticatedTranscript: context(0) + transcript, initiator: initiator)
        self.ephemeral = nil
    }
    func start() throws -> Data {
        try run(.initial) {
            guard initiator else { throw Failure.invalidState }
            let packet = try hello(1); transcript = packet; state = .helloSent; return packet
        }
    }
    func respond(to packet: Data) throws -> Data {
        try run(.initial) {
            guard !initiator else { throw Failure.invalidState }
            let peer = try verify(packet, type: 1); transcript = packet
            let response = try hello(2); transcript += response
            try derive(peer); state = .responseSent; return response
        }
    }
    func finish(response: Data) throws -> Data {
        try run(.helloSent) {
            let peer = try verify(response, type: 2); transcript += response
            try derive(peer); guard let session else { throw Failure.invalidState }
            let packet = try session.seal(context(3)); state = .finishSent; return packet
        }
    }
    func confirm(finished: Data) throws -> (packet: Data, session: SecureSession) {
        try run(.responseSent) {
            guard let session, try session.open(finished) == context(3) else { throw Failure.invalidMessage }
            let packet = try session.seal(context(4)); state = .complete; self.session = nil
            return (packet, session)
        }
    }
    func complete(confirmation: Data) throws -> SecureSession {
        try run(.finishSent) {
            guard let session, try session.open(confirmation) == context(4) else { throw Failure.invalidMessage }
            state = .complete; self.session = nil; return session
        }
    }
}
