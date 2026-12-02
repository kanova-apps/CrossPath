import XCTest
import CryptoKit
import Security
@testable import CrossPath

nonisolated final class DeviceIdentityServiceTests: XCTestCase {
    @MainActor func testPersistentIdentityAndSignature() throws {
        let namespace = "CrossPath.tests.\(UUID().uuidString)"
        let id = UUID()
        defer {
            SecItemDelete([kSecClass as String: kSecClassGenericPassword,
                           kSecAttrService as String: namespace] as CFDictionary)
        }
        let first = DeviceIdentityService(service: namespace)
        let identity = try first.identity(for: id)
        let second = DeviceIdentityService(service: namespace)
        XCTAssertEqual(identity, try second.identity(for: id))
        XCTAssertEqual(identity.publicKey.count, 32)
        XCTAssertEqual(identity.fingerprint.count, 64)
        let data = Data("test".utf8)
        let signature = try second.sign(data, for: id)
        let key = try Curve25519.Signing.PublicKey(rawRepresentation: identity.publicKey)
        XCTAssertTrue(key.isValidSignature(signature, for: data))
        XCTAssertFalse(key.isValidSignature(signature, for: Data("changed".utf8)))
        XCTAssertNotEqual(identity.publicKey, try second.identity(for: UUID()).publicKey)
    }
}
