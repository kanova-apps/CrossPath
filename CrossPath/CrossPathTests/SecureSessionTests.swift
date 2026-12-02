import XCTest
import CryptoKit
@testable import CrossPath

final class SecureSessionTests: XCTestCase {
    @MainActor func testRoundTripAndReplay() throws {
        let a = Curve25519.KeyAgreement.PrivateKey()
        let b = Curve25519.KeyAgreement.PrivateKey()
        let transcript = a.publicKey.rawRepresentation + b.publicKey.rawRepresentation
        let sender = try SecureSession(sharedSecret: a.sharedSecretFromKeyAgreement(with: b.publicKey), authenticatedTranscript: transcript, initiator: true)
        let receiver = try SecureSession(sharedSecret: b.sharedSecretFromKeyAgreement(with: a.publicKey), authenticatedTranscript: transcript, initiator: false)
        let payload = Data("test".utf8)
        let packet = try sender.seal(payload)
        var modified = packet
        modified[modified.index(before: modified.endIndex)] ^= 1
        XCTAssertThrowsError(try receiver.open(modified))
        XCTAssertEqual(try receiver.open(packet), payload)
        XCTAssertThrowsError(try receiver.open(packet))
        XCTAssertEqual(try sender.open(receiver.seal(payload)), payload)
        sender.close()
        XCTAssertThrowsError(try sender.seal(payload))
    }
}
