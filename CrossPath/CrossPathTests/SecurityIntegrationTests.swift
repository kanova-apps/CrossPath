import Foundation
import XCTest
import CryptoKit
@testable import CrossPath

final class SecurityIntegrationTests: XCTestCase {
    @MainActor func testEncryptedConnectionRoundTripAndReplay() throws {
        let identity = DeviceIdentityService(service: "CrossPath.integration." + UUID().uuidString)
        defer { try? identity.deleteAllIdentities() }
        let a = UUID(), b = UUID()
        let ak = try identity.identity(for: a).publicKey
        let bk = try identity.identity(for: b).publicKey
        let ca = SecureSessionCoordinator(local: a, identity: identity, verifiedKey: { $0 == b ? bk : nil }, isBlocked: { _ in false })
        let cb = SecureSessionCoordinator(local: b, identity: identity, verifiedKey: { $0 == a ? ak : nil }, isBlocked: { _ in false })
        let client = SecureBluetoothLink(peer: b, transportID: UUID(), coordinator: ca, maximumFrameSize: 20, initiator: true)
        let server = SecureBluetoothLink(peer: a, transportID: UUID(), coordinator: cb, maximumFrameSize: 20, initiator: false)
        defer { client.close(); server.close() }
        func relay(_ frames: [Data], to link: SecureBluetoothLink) throws -> [Data] {
            var replies: [Data] = []
            for frame in frames { replies += try link.receive(frame).replyFrames }
            return replies
        }
        let response = try relay(client.start(), to: server)
        let finished = try relay(response, to: client)
        let confirmation = try relay(finished, to: server)
        XCTAssertTrue(try relay(confirmation, to: client).isEmpty)
        XCTAssertTrue(client.isEstablished)
        XCTAssertTrue(server.isEstablished)
        let message = ConnectionMessage(requestID: UUID(), type: .request, senderID: a, recipientID: b, expiresAt: Date().addingTimeInterval(3600))
        let frames = try client.sealConnection(message)
        var received: [ConnectionMessage] = []
        for frame in frames { if let value = try server.receive(frame).connection { received.append(value) } }
        XCTAssertEqual(received, [message])
        let ack = try XCTUnwrap(ConnectionMessage.acknowledgment(for: message))
        var replies: [ConnectionMessage] = []
        for frame in try server.sealConnection(ack) { if let value = try client.receive(frame).connection { replies.append(value) } }
        XCTAssertEqual(replies, [ack])
        XCTAssertThrowsError(try relay(frames, to: server))
        XCTAssertFalse(server.isEstablished)
    }

    @MainActor func testVerifiedOnlyPolicyAndRevocation() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let local = UUID(), peer = UUID()
        let key = Curve25519.Signing.PrivateKey().publicKey.rawRepresentation
        let store = try TrustedPeerStore(localProfileID: local, directory: dir)
        let bootstrap = PublicIdentityBootstrap(profileID: peer, publicKey: key)
        XCTAssertTrue(SecureBluetoothPeerBinding.permitsBootstrap(bootstrap, store: store, verifiedOnly: false))
        XCTAssertFalse(SecureBluetoothPeerBinding.permitsBootstrap(bootstrap, store: store, verifiedOnly: true))
        let pin = try store.pinVerifiedKey(key, for: peer)
        XCTAssertFalse(SecureBluetoothPeerBinding.permitsBootstrap(bootstrap, store: store, verifiedOnly: true))
        try store.confirmFingerprint(pin.fingerprint, for: peer)
        XCTAssertTrue(SecureBluetoothPeerBinding.permitsBootstrap(bootstrap, store: store, verifiedOnly: true))
        try store.revokeVerification(for: peer)
        XCTAssertFalse(SecureBluetoothPeerBinding.permitsBootstrap(bootstrap, store: store, verifiedOnly: true))
        let changed = PublicIdentityBootstrap(profileID: peer, publicKey: Curve25519.Signing.PrivateKey().publicKey.rawRepresentation)
        XCTAssertFalse(SecureBluetoothPeerBinding.permitsBootstrap(changed, store: store, verifiedOnly: false))
    }

    func testConnectionPacketBoundsAndUnknownKind() throws {
        let packet = try SecureBluetoothPacket(kind: .connection, payload: Data(repeating: 0, count: 548))
        XCTAssertEqual(packet.encode().count, 550)
        XCTAssertEqual(try SecureBluetoothPacket(data: packet.encode()), packet)
        XCTAssertThrowsError(try SecureBluetoothPacket(kind: .connection, payload: Data(repeating: 0, count: 549)))
        XCTAssertThrowsError(try SecureBluetoothPacket(kind: .connection, payload: Data(repeating: 0, count: 36)))
        var invalid = packet.encode()
        invalid[1] = 255
        XCTAssertThrowsError(try SecureBluetoothPacket(data: invalid))
    }
}
