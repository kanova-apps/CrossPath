import XCTest
import CryptoKit
@testable import CrossPath

nonisolated final class TrustedPeerStoreTests: XCTestCase {
    @MainActor func testPersistenceAndKeyChange() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let local = UUID(), remote = UUID()
        let key = Curve25519.Signing.PrivateKey().publicKey.rawRepresentation
        let store = try TrustedPeerStore(localProfileID: local, directory: dir)
        let peer = try store.pinVerifiedKey(key, for: remote)
        XCTAssertEqual(try store.pinVerifiedKey(key, for: remote), peer)
        let reopened = try TrustedPeerStore(localProfileID: local, directory: dir)
        XCTAssertEqual(reopened.identity(for: remote), peer)
        XCTAssertThrowsError(try reopened.pinVerifiedKey(Curve25519.Signing.PrivateKey().publicKey.rawRepresentation, for: remote)) {
            XCTAssertEqual($0 as? TrustedPeerError, .keyChanged)
        }
        XCTAssertEqual(reopened.identity(for: remote), peer)
    }

    @MainActor func testRejectSelfAndMalformedKey() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let local = UUID()
        let store = try TrustedPeerStore(localProfileID: local, directory: dir)
        XCTAssertThrowsError(try store.pinVerifiedKey(Data(), for: UUID()))
        XCTAssertThrowsError(try store.pinVerifiedKey(Curve25519.Signing.PrivateKey().publicKey.rawRepresentation, for: local))
    }
}
