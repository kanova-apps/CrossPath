import XCTest
import Foundation
import CryptoKit
@testable import CrossPath

nonisolated final class ConnectionSignatureServiceTests: XCTestCase {
    func testSignedEnvelopeAndTampering() throws {
        let sender = UUID(), recipient = UUID()
        let message = ConnectionMessage(requestID: UUID(), type: .accept, senderID: sender, recipientID: recipient)
        let payload = try ConnectionMessageCodec().encode(message)
        let key = Curve25519.Signing.PrivateKey()
        let signature = try key.signature(for: Data("CrossPath.connection.signature.v1\0".utf8) + payload)
        let envelope = SignedConnectionMessage(payload: payload, publicKey: key.publicKey.rawRepresentation, signature: signature)
        let service = ConnectionSignatureService()
        let wire = try service.encode(envelope)
        XCTAssertLessThanOrEqual(wire.count, 512)
        XCTAssertEqual(try service.decode(wire), envelope)
        XCTAssertEqual(try service.verify(envelope, expectedSender: sender, localProfileID: recipient, trustedPublicKey: envelope.publicKey), message)
        let tampered = SignedConnectionMessage(payload: payload + Data([0]), publicKey: envelope.publicKey, signature: signature)
        XCTAssertThrowsError(try service.verify(tampered, expectedSender: sender, localProfileID: recipient, trustedPublicKey: envelope.publicKey))
        XCTAssertThrowsError(try service.verify(envelope, expectedSender: UUID(), localProfileID: recipient, trustedPublicKey: envelope.publicKey))
        XCTAssertThrowsError(try service.verify(envelope, expectedSender: sender, localProfileID: recipient, trustedPublicKey: Data(repeating: 0, count: 32)))
        XCTAssertThrowsError(try service.decode(Data([2, 0])))
    }
}
