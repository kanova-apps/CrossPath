//
//  BluetoothPeerRegistryTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-02.
//

import XCTest
@testable import CrossPath

@MainActor
final class BluetoothPeerRegistryTests: XCTestCase {

    func testAssociation() {

        let registry = BluetoothPeerRegistry()

        let localID = UUID()
        let remoteID = UUID()

        let session = BluetoothPeerSessionID(
            transportID: UUID(),
            role: .remotePeripheral
        )

        XCTAssertTrue(
            registry.associate(
                sessionID: session,
                profileID: remoteID,
                localProfileID: localID
            )
        )

        XCTAssertEqual(
            registry.profileID(for: session),
            remoteID
        )
    }

    func testRejectSelfAssociation() {

        let registry = BluetoothPeerRegistry()

        let localID = UUID()

        let session = BluetoothPeerSessionID(
            transportID: UUID(),
            role: .remoteCentral
        )

        XCTAssertFalse(
            registry.associate(
                sessionID: session,
                profileID: localID,
                localProfileID: localID
            )
        )

        XCTAssertEqual(registry.count, 0)
    }

    func testRejectConflictingIdentity() {

        let registry = BluetoothPeerRegistry()

        let localID = UUID()
        let remoteID = UUID()

        let session = BluetoothPeerSessionID(
            transportID: UUID(),
            role: .remotePeripheral
        )

        XCTAssertTrue(
            registry.associate(
                sessionID: session,
                profileID: remoteID,
                localProfileID: localID
            )
        )

        XCTAssertFalse(
            registry.associate(
                sessionID: session,
                profileID: UUID(),
                localProfileID: localID
            )
        )

        XCTAssertEqual(
            registry.profileID(for: session),
            remoteID
        )
    }

    func testRoleIsolation() {

        let registry = BluetoothPeerRegistry()

        let transportID = UUID()
        let localID = UUID()

        let peripheral = BluetoothPeerSessionID(
            transportID: transportID,
            role: .remotePeripheral
        )

        let central = BluetoothPeerSessionID(
            transportID: transportID,
            role: .remoteCentral
        )

        XCTAssertTrue(
            registry.associate(
                sessionID: peripheral,
                profileID: UUID(),
                localProfileID: localID
            )
        )

        XCTAssertTrue(
            registry.associate(
                sessionID: central,
                profileID: UUID(),
                localProfileID: localID
            )
        )

        XCTAssertEqual(registry.count, 2)
    }

    func testValidMessage() throws {

        let registry = BluetoothPeerRegistry()

        let localID = UUID()
        let remoteID = UUID()

        let session = BluetoothPeerSessionID(
            transportID: UUID(),
            role: .remoteCentral
        )

        XCTAssertTrue(
            registry.associate(
                sessionID: session,
                profileID: remoteID,
                localProfileID: localID,
                supportsConnectionMessages: true
            )
        )

        let message = ConnectionMessage(
            requestID: UUID(),
            type: .request,
            senderID: remoteID,
            recipientID: localID,
            expiresAt: Date().addingTimeInterval(3600)
        )

        let received = try registry.validate(
            message,
            from: session,
            localProfileID: localID
        )

        XCTAssertTrue(received.hasMatchingSender)

        XCTAssertEqual(received.message, message)
    }

    func testRejectUnknownPeer() {

        let registry = BluetoothPeerRegistry()

        let localID = UUID()

        let message = ConnectionMessage(
            requestID: UUID(),
            type: .request,
            senderID: UUID(),
            recipientID: localID,
            expiresAt: Date().addingTimeInterval(3600)
        )

        let session = BluetoothPeerSessionID(
            transportID: UUID(),
            role: .remoteCentral
        )

        XCTAssertThrowsError(
            try registry.validate(
                message,
                from: session,
                localProfileID: localID
            )
        )
    }

    func testCleanup() {

        let registry = BluetoothPeerRegistry()

        let localID = UUID()

        let session = BluetoothPeerSessionID(
            transportID: UUID(),
            role: .remotePeripheral
        )

        registry.associate(
            sessionID: session,
            profileID: UUID(),
            localProfileID: localID
        )

        registry.remove(session)

        XCTAssertEqual(registry.count, 0)
    }
}
