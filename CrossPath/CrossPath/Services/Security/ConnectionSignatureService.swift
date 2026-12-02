import Foundation
import CryptoKit

nonisolated struct ConnectionSignatureService: Sendable {
    private static let domain = Data("CrossPath.connection.signature.v1\0".utf8)
    private let codec = ConnectionMessageCodec()
    static let wireTag: UInt8 = 3
    static let overhead = 97

    @MainActor func sign(_ message: ConnectionMessage, localProfileID: UUID,
                         identityService: DeviceIdentityService) throws -> SignedConnectionMessage {
        guard message.senderID == localProfileID else { throw ConnectionSignatureError.identityMismatch }
        let payload = try codec.encode(message)
        guard payload.count <= ConnectionPolicy.maximumMessageSize - Self.overhead else {
            throw ConnectionSignatureError.oversizedPayload
        }
        let identity = try identityService.identity(for: localProfileID)
        let signature = try identityService.sign(Self.domain + payload, for: localProfileID)
        return SignedConnectionMessage(payload: payload, publicKey: identity.publicKey, signature: signature)
    }

    func verify(_ envelope: SignedConnectionMessage, expectedSender: UUID,
                localProfileID: UUID, trustedPublicKey: Data) throws -> ConnectionMessage {
        guard envelope.publicKey.count == 32, envelope.signature.count == 64,
              !envelope.payload.isEmpty,
              envelope.payload.count <= ConnectionPolicy.maximumMessageSize - Self.overhead else {
            throw ConnectionSignatureError.malformedEnvelope
        }
        guard envelope.publicKey == trustedPublicKey else { throw ConnectionSignatureError.untrustedPeer }
        let key = try Curve25519.Signing.PublicKey(rawRepresentation: envelope.publicKey)
        guard key.isValidSignature(envelope.signature, for: Self.domain + envelope.payload) else {
            throw ConnectionSignatureError.invalidSignature
        }
        let message = try codec.decode(envelope.payload)
        guard message.senderID == expectedSender, message.recipientID == localProfileID else {
            throw ConnectionSignatureError.identityMismatch
        }
        return message
    }

    func encode(_ envelope: SignedConnectionMessage) throws -> Data {
        guard envelope.publicKey.count == 32, envelope.signature.count == 64,
              !envelope.payload.isEmpty else { throw ConnectionSignatureError.malformedEnvelope }
        guard envelope.payload.count <= ConnectionPolicy.maximumMessageSize - Self.overhead else {
            throw ConnectionSignatureError.oversizedPayload
        }
        return Data([Self.wireTag]) + envelope.publicKey + envelope.signature + envelope.payload
    }

    func decode(_ data: Data) throws -> SignedConnectionMessage {
        guard data.count > Self.overhead, data.count <= ConnectionPolicy.maximumMessageSize,
              data.first == Self.wireTag else { throw ConnectionSignatureError.malformedEnvelope }
        return SignedConnectionMessage(payload: Data(data.dropFirst(Self.overhead)),
            publicKey: Data(data.dropFirst().prefix(32)),
            signature: Data(data.dropFirst(33).prefix(64)))
    }
}
