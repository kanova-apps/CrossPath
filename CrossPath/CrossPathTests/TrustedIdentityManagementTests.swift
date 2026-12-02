import XCTest
import CryptoKit
@testable import CrossPath

nonisolated final class TrustedIdentityManagementTests: XCTestCase {
    @MainActor func testConfirmAndRevokePreservesPin() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let local = UUID(), remote = UUID()
        let key = Curve25519.Signing.PrivateKey().publicKey.rawRepresentation
        let store = try TrustedPeerStore(localProfileID: local, directory: dir)
        let peer = try store.pinVerifiedKey(key, for: remote)
        XCTAssertNil(store.independentlyVerifiedKey(for: remote))
        XCTAssertThrowsError(try store.confirmFingerprint("wrong", for: remote))
        try store.confirmFingerprint(peer.fingerprint, for: remote)
        XCTAssertEqual(store.independentlyVerifiedKey(for: remote), key)
        try store.revokeVerification(for: remote)
        let reopened = try TrustedPeerStore(localProfileID: local, directory: dir)
        XCTAssertNil(reopened.independentlyVerifiedKey(for: remote))
        XCTAssertEqual(reopened.identities.first?.publicKey, key)
        XCTAssertThrowsError(try reopened.pinVerifiedKey(Curve25519.Signing.PrivateKey().publicKey.rawRepresentation, for: remote))
        XCTAssertThrowsError(try reopened.revokeVerification(for: UUID()))
    }
}
