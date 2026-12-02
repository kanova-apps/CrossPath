import Foundation
import XCTest
@testable import CrossPath

final class SecureSessionCoordinatorTests: XCTestCase {
    @MainActor func testLifecycle() throws {
        let identity = DeviceIdentityService(service: "CrossPath.coordinator.tests")
        let a = UUID(), b = UUID()
        let ak = try identity.identity(for: a).publicKey
        let bk = try identity.identity(for: b).publicKey
        let client = SecureSessionCoordinator(local: a, identity: identity, verifiedKey: { $0 == b ? bk : nil }, isBlocked: { _ in false })
        let server = SecureSessionCoordinator(local: b, identity: identity, verifiedKey: { $0 == a ? ak : nil }, isBlocked: { _ in false })
        let hello = try client.start(peer: b)
        let response = try server.respond(peer: a, hello: hello)
        let finished = try client.finish(peer: b, response: response)
        let confirmation = try server.confirm(peer: a, finished: finished)
        try client.complete(peer: b, confirmation: confirmation)
        let payload = Data("hello".utf8)
        let packet = try client.seal(payload, for: b)
        XCTAssertEqual(try server.open(packet, from: a), payload)
        XCTAssertThrowsError(try server.open(packet, from: a))
        XCTAssertThrowsError(try server.seal(payload, for: a))
        client.invalidate(b)
        XCTAssertThrowsError(try client.seal(payload, for: b))
        XCTAssertThrowsError(try client.start(peer: UUID()))
    }
}
