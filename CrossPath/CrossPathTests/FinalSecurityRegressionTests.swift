import Foundation
import XCTest
import CryptoKit
@testable import CrossPath

final class FinalSecurityRegressionTests: XCTestCase {
    @MainActor func testSequenceAndDirection() throws {
        let a = Curve25519.KeyAgreement.PrivateKey()
        let b = Curve25519.KeyAgreement.PrivateKey()
        let secret = try a.sharedSecretFromKeyAgreement(with: b.publicKey)
        let transcript = a.publicKey.rawRepresentation + b.publicKey.rawRepresentation
        let sender = try SecureSession(sharedSecret: secret, authenticatedTranscript: transcript, initiator: true)
        let receiver = try SecureSession(sharedSecret: secret, authenticatedTranscript: transcript, initiator: false)
        let first = try sender.seal(Data([1]))
        let second = try sender.seal(Data([2]))
        XCTAssertThrowsError(try receiver.open(second))
        XCTAssertThrowsError(try sender.open(first))
        XCTAssertEqual(try receiver.open(first), Data([1]))
        XCTAssertEqual(try receiver.open(second), Data([2]))
        XCTAssertThrowsError(try receiver.open(first))
        XCTAssertThrowsError(try sender.seal(Data(repeating: 0, count: 513)))
        receiver.close()
        XCTAssertThrowsError(try receiver.open(second))
    }

    @MainActor func testTranscriptMismatch() throws {
        let a = Curve25519.KeyAgreement.PrivateKey(), b = Curve25519.KeyAgreement.PrivateKey()
        let secret = try a.sharedSecretFromKeyAgreement(with: b.publicKey)
        let sender = try SecureSession(sharedSecret: secret, authenticatedTranscript: Data([1]), initiator: true)
        let receiver = try SecureSession(sharedSecret: secret, authenticatedTranscript: Data([2]), initiator: false)
        XCTAssertThrowsError(try receiver.open(sender.seal(Data([42]))))
    }

    @MainActor func testBootstrapPolicy() throws {
        let local = UUID(), remote = UUID()
        let key = Curve25519.Signing.PrivateKey().publicKey.rawRepresentation
        let bootstrap = PublicIdentityBootstrap(profileID: remote, publicKey: key)
        let packet = try bootstrap.encode()
        XCTAssertEqual(packet.count, 49)
        XCTAssertEqual(try PublicIdentityBootstrap.decode(packet), bootstrap)
        XCTAssertThrowsError(try PublicIdentityBootstrap.decode(Data(packet.dropLast())))
        var badVersion = packet
        badVersion[0] = 255
        XCTAssertThrowsError(try PublicIdentityBootstrap.decode(badVersion))
        XCTAssertThrowsError(try bootstrap.validate(localID: remote, blocked: false, pinnedKey: nil))
        XCTAssertThrowsError(try bootstrap.validate(localID: local, blocked: true, pinnedKey: nil))
        XCTAssertThrowsError(try bootstrap.validate(localID: local, blocked: false, pinnedKey: Data(repeating: 0, count: 32)))
        XCTAssertNoThrow(try bootstrap.validate(localID: local, blocked: false, pinnedKey: key))
    }

    @MainActor func testKeychainResetAndExportExclusion() throws {
        let namespace = "CrossPath.security.regression." + UUID().uuidString
        let identity = DeviceIdentityService(service: namespace)
        let id = UUID()
        let defaults = try XCTUnwrap(UserDefaults(suiteName: namespace))
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(namespace)
        defer {
            try? identity.deleteAllIdentities()
            defaults.removePersistentDomain(forName: namespace)
            try? FileManager.default.removeItem(at: root)
        }
        let before = try identity.identity(for: id).publicKey
        let service = try PersonalDataService(defaults: defaults, root: root)
        let export = try XCTUnwrap(PropertyListSerialization.propertyList(from: service.exportData(), options: [], format: nil) as? [String: Any])
        XCTAssertEqual(Set(export.keys), Set(["version", "exportedAt", "preferences", "files"]))
        XCTAssertTrue((export["files"] as? [String: Data])?.isEmpty == true)
        try service.deleteStoredData { try identity.deleteAllIdentities() }
        let reopened = DeviceIdentityService(service: namespace)
        XCTAssertNotEqual(try reopened.identity(for: id).publicKey, before)
    }

    @MainActor func testFailedKeyDeletionPreservesPreferences() throws {
        enum Expected: Error { case failure }
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("keep", forKey: "crosspath.test")
        let service = try PersonalDataService(defaults: defaults, root: FileManager.default.temporaryDirectory.appendingPathComponent(suite))
        XCTAssertThrowsError(try service.deleteStoredData { throw Expected.failure })
        XCTAssertEqual(defaults.string(forKey: "crosspath.test"), "keep")
    }
}
