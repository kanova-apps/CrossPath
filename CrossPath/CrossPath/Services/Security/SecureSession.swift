import Foundation
import CryptoKit

// Transport-independent primitive. Integrate only with a fresh, mutually signed
// transcript and independently verified peer keys. Never reuse a session.
@MainActor final class SecureSession {
    enum Failure: Error { case invalidTranscript, expired, invalidPacket, unexpectedSequence }
    private let sendKey: SymmetricKey
    private let receiveKey: SymmetricKey
    private let binding: Data
    private let deadline: ContinuousClock.Instant
    private var sent: UInt64 = 0
    private var received: UInt64 = 0
    private var closed = false

    init(sharedSecret: SharedSecret, authenticatedTranscript: Data, initiator: Bool) throws {
        guard !authenticatedTranscript.isEmpty else { throw Failure.invalidTranscript }
        binding = Data(SHA256.hash(data: authenticatedTranscript))
        let a = sharedSecret.hkdfDerivedSymmetricKey(using: SHA256.self, salt: binding,
            sharedInfo: Data("CrossPath.session.v1.initiator".utf8), outputByteCount: 32)
        let b = sharedSecret.hkdfDerivedSymmetricKey(using: SHA256.self, salt: binding,
            sharedInfo: Data("CrossPath.session.v1.responder".utf8), outputByteCount: 32)
        sendKey = initiator ? a : b
        receiveKey = initiator ? b : a
        deadline = ContinuousClock.now.advanced(by: .seconds(300))
    }

    private func check() throws {
        guard !closed, ContinuousClock.now < deadline else { throw Failure.expired }
    }

    private func header(_ sequence: UInt64) -> Data {
        Data((0..<8).map { UInt8(truncatingIfNeeded: sequence >> ((7 - $0) * 8)) })
    }

    func seal(_ plaintext: Data) throws -> Data {
        try check()
        guard plaintext.count <= 512, sent < UInt64.max else { throw Failure.invalidPacket }
        let h = header(sent)
        let box = try AES.GCM.seal(plaintext, using: sendKey, authenticating: binding + h)
        guard let combined = box.combined else { throw Failure.invalidPacket }
        sent += 1
        return h + combined
    }

    func open(_ packet: Data) throws -> Data {
        try check()
        guard (36...548).contains(packet.count), received < UInt64.max else { throw Failure.invalidPacket }
        let h = Data(packet.prefix(8))
        guard h == header(received) else { throw Failure.unexpectedSequence }
        let box = try AES.GCM.SealedBox(combined: Data(packet.dropFirst(8)))
        let plaintext = try AES.GCM.open(box, using: receiveKey, authenticating: binding + h)
        received += 1
        return plaintext
    }

    func close() { closed = true }
}
