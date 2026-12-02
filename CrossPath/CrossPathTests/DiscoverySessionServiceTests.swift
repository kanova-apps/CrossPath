import Foundation
import XCTest
@testable import CrossPath

final class DiscoverySessionServiceTests: XCTestCase {
    @MainActor
    func testStartStop() throws {
        let s = DiscoverySessionService()
        defer { s.stop() }
        s.start(duration: .fifteenMinutes)
        XCTAssertEqual(s.session?.duration, .fifteenMinutes)
        s.stop()
        XCTAssertNil(s.session)
    }

    @MainActor
    func testRestart() throws {
        let s = DiscoverySessionService()
        defer { s.stop() }
        s.start(duration: .fifteenMinutes)
        let first = s.session?.id
        s.start(duration: .unlimited)
        XCTAssertNotEqual(s.session?.id, first)
        XCTAssertEqual(s.session?.duration, .unlimited)
    }

    @MainActor
    func testValidateActive() throws {
        let s = DiscoverySessionService()
        defer { s.stop() }
        var expired = false
        s.onSessionExpired = { expired = true }
        s.start(duration: .unlimited)
        s.validateSession()
        XCTAssertFalse(expired)
        XCTAssertNotNil(s.session)
    }

}
