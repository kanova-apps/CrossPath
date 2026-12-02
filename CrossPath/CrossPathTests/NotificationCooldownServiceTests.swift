import XCTest
@testable import CrossPath

nonisolated final class NotificationCooldownServiceTests: XCTestCase {
    @MainActor func testCooldownPersists() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let now = Date()
        let first = NotificationCooldownService(defaults: defaults)
        XCTAssertTrue(first.claim("match", interval: 60, now: now))
        let second = NotificationCooldownService(defaults: defaults)
        XCTAssertFalse(second.claim("match", interval: 60, now: now.addingTimeInterval(59)))
        XCTAssertTrue(second.claim("match", interval: 60, now: now.addingTimeInterval(60)))
        XCTAssertTrue(second.claim("other", interval: 60, now: now))
    }
}
