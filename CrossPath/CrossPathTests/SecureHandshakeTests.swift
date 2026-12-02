import Foundation
import XCTest
import CryptoKit
@testable import CrossPath

final class SecureHandshakeTests: XCTestCase {
    @MainActor func testHandshakeAndReplay() throws {
        let identity = DeviceIdentityService(service: "CrossPath.handshake.tests")
        let a = UUID(), b = UUID()
        let ak = try identity.identity(for: a).publicKey
        let bk = try identity.identity(for: b).publicKey
        let client = try SecureHandshakeService(local: a, remote: b, verifiedRemoteKey: bk, identity: identity, initiator: true)
        let server = try SecureHandshakeService(local: b, remote: a, verifiedRemoteKey: ak, identity: identity, initiator: false)
        let hello = try client.start()
        let response = try server.respond(to: hello)
        let finished = try client.finish(response: response)
        let result = try server.confirm(finished: finished)
        let session = try client.complete(confirmation: result.packet)
        let payload = Data("hello".utf8)
        let packet = try session.seal(payload)
        XCTAssertEqual(try result.session.open(packet), payload)
        XCTAssertThrowsError(try result.session.open(packet))
        let fresh = try SecureHandshakeService(local: b, remote: a, verifiedRemoteKey: ak, identity: identity, initiator: false)
        _ = try fresh.respond(to: hello)
        XCTAssertThrowsError(try fresh.confirm(finished: finished))
    }
    @MainActor func testWrongKeyRejected() throws {
        let identity = DeviceIdentityService(service: "CrossPath.handshake.tests")
        let a = UUID(), b = UUID()
        let client = try SecureHandshakeService(local: a, remote: b, verifiedRemoteKey: identity.identity(for: b).publicKey, identity: identity, initiator: true)
        let server = try SecureHandshakeService(local: b, remote: a, verifiedRemoteKey: Curve25519.Signing.PrivateKey().publicKey.rawRepresentation, identity: identity, initiator: false)
        let hello = try client.start()
        XCTAssertThrowsError(try server.respond(to: hello))
    }
}
