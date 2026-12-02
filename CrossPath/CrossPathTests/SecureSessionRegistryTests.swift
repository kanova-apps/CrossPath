import Foundation
import CryptoKit
import XCTest
@testable import CrossPath

final class SecureSessionRegistryTests: XCTestCase {
    @MainActor func testInvalidation() throws {
        let a = Curve25519.KeyAgreement.PrivateKey(), b = Curve25519.KeyAgreement.PrivateKey()
        let session = try SecureSession(sharedSecret: a.sharedSecretFromKeyAgreement(with: b.publicKey), authenticatedTranscript: Data([1]), initiator: true)
        let registry = SecureSessionRegistry(), peer = UUID()
        try registry.install(session, for: peer, deadline: ContinuousClock.now.advanced(by: .seconds(60)))
        XCTAssertNotNil(registry.session(for: peer))
        XCTAssertNil(registry.session(for: UUID()))
        registry.invalidate(peer)
        XCTAssertNil(registry.session(for: peer))
        XCTAssertThrowsError(try session.seal(Data([1])))
    }
}
