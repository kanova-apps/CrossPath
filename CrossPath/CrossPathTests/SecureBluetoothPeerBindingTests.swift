import XCTest
import CryptoKit
@testable import CrossPath

nonisolated final class SecureBluetoothPeerBindingTests: XCTestCase {
    @MainActor func testPinIsNotIndependentVerification() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let local = UUID(), peer = UUID()
        let store = try TrustedPeerStore(localProfileID: local, directory: dir)
        let key = Curve25519.Signing.PrivateKey().publicKey.rawRepresentation
        let pinned = try store.pinVerifiedKey(key, for: peer)
        XCTAssertNil(store.independentlyVerifiedKey(for: peer))
        XCTAssertNil(SecureBluetoothPeerBinding.makeLink(local: local, peer: peer, transportID: UUID(), initiator: true, directory: dir, isBlocked: { _ in false }))
        XCTAssertThrowsError(try store.confirmFingerprint("wrong", for: peer))
        try store.confirmFingerprint(pinned.fingerprint, for: peer)
        let reopened = try TrustedPeerStore(localProfileID: local, directory: dir)
        XCTAssertEqual(reopened.independentlyVerifiedKey(for: peer), key)
        XCTAssertNotNil(SecureBluetoothPeerBinding.makeLink(local: local, peer: peer, transportID: UUID(), initiator: true, directory: dir, isBlocked: { _ in false }))
        XCTAssertNil(SecureBluetoothPeerBinding.makeLink(local: local, peer: peer, transportID: UUID(), initiator: true, directory: dir, isBlocked: { _ in true }))
    }
}
