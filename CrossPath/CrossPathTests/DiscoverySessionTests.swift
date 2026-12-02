import Foundation
import XCTest
@testable import CrossPath

final class DiscoverySessionTests: XCTestCase {
    func testExpired() throws {
        let s = DiscoverySession(duration: .fifteenMinutes, startedAt: .now.addingTimeInterval(-1800))
        XCTAssertTrue(s.isExpired)
        XCTAssertEqual(s.remainingTime, 0)
        XCTAssertEqual(s.progress, 0)
        XCTAssertEqual(s.formattedRemainingTime, "00:00")
    }

    func testUnlimited() throws {
        let s = DiscoverySession(duration: .unlimited)
        XCTAssertNil(s.expiresAt)
        XCTAssertNil(s.remainingTime)
        XCTAssertFalse(s.isExpired)
        XCTAssertEqual(s.progress, 1)
        XCTAssertEqual(s.formattedRemainingTime, "Unlimited")
    }

    func testExpiryDate() throws {
        let start = Date()
        let s = DiscoverySession(duration: .thirtyMinutes, startedAt: start)
        XCTAssertEqual(s.expiresAt, start.addingTimeInterval(1800))
        XCTAssertFalse(s.isExpired)
    }

}
