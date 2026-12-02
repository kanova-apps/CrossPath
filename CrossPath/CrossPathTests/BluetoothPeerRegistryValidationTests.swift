import Foundation
import XCTest
@testable import CrossPath

nonisolated final class BluetoothPeerRegistryValidationTests: XCTestCase {
    @MainActor func testValidationAndRejection() throws {
        let registry = BluetoothPeerRegistry()
        let local = UUID(), remote = UUID()
        let session = BluetoothPeerSessionID(transportID: UUID(), role: .remoteCentral)
        let now = Date(timeIntervalSinceReferenceDate: 100)
        let message = ConnectionMessage(requestID: UUID(), type: .request, senderID: remote, recipientID: local, createdAt: now, expiresAt: now.addingTimeInterval(10))
        XCTAssertThrowsError(try registry.validate(message, from: session, localProfileID: local, at: now))
        XCTAssertTrue(registry.associate(sessionID: session, profileID: remote, localProfileID: local, at: now))
        XCTAssertThrowsError(try registry.validate(message, from: session, localProfileID: local, at: now))
        registry.updateCapability(for: session, supportsConnectionMessages: true)
        XCTAssertEqual(try registry.validate(message, from: session, localProfileID: local, at: now).message, message)
        XCTAssertThrowsError(try registry.validate(message, from: session, localProfileID: UUID(), at: now))
        XCTAssertThrowsError(try registry.validate(message, from: session, localProfileID: local, at: now.addingTimeInterval(10)))
        let spoof = ConnectionMessage(requestID: UUID(), type: .cancel, senderID: UUID(), recipientID: local)
        XCTAssertThrowsError(try registry.validate(spoof, from: session, localProfileID: local, at: now))
    }
    @MainActor func testConflictingAssociationAndRoleIsolation() {
        let registry = BluetoothPeerRegistry()
        let local = UUID(), remote = UUID(), transport = UUID()
        let a = BluetoothPeerSessionID(transportID: transport, role: .remoteCentral)
        let b = BluetoothPeerSessionID(transportID: transport, role: .remotePeripheral)
        XCTAssertFalse(registry.associate(sessionID: a, profileID: local, localProfileID: local))
        XCTAssertTrue(registry.associate(sessionID: a, profileID: remote, localProfileID: local))
        XCTAssertFalse(registry.associate(sessionID: a, profileID: UUID(), localProfileID: local))
        XCTAssertTrue(registry.associate(sessionID: b, profileID: remote, localProfileID: local))
        XCTAssertEqual(registry.count, 2)
        registry.removeProfile(remote)
        XCTAssertEqual(registry.count, 0)
    }
    @MainActor func testPruneAndCapacity() {
        let registry = BluetoothPeerRegistry(), local = UUID()
        let now = Date(timeIntervalSinceReferenceDate: 100)
        for _ in 0..<128 {
            XCTAssertTrue(registry.associate(sessionID: .init(transportID: UUID(), role: .remoteCentral), profileID: UUID(), localProfileID: local, at: now))
        }
        XCTAssertFalse(registry.associate(sessionID: .init(transportID: UUID(), role: .remoteCentral), profileID: UUID(), localProfileID: local, at: now))
        registry.prune(at: now.addingTimeInterval(45))
        XCTAssertEqual(registry.count, 0)
    }
}
