import XCTest
@testable import CrossPath

@MainActor final class ResetRecoveryTests: XCTestCase {
    func testFailedResetCanBeRetried() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        let service = try PersonalDataService(defaults: defaults, root: root)
        defaults.set("test", forKey: "crosspath.test")
        XCTAssertThrowsError(try service.deleteStoredData { throw CocoaError(.fileWriteNoPermission) })
        XCTAssertTrue(PersonalDataService.resetPending(defaults: defaults))
        XCTAssertEqual(defaults.string(forKey: "crosspath.test"), "test")
        try service.deleteStoredData {}
        XCTAssertFalse(PersonalDataService.resetPending(defaults: defaults))
        XCTAssertNil(defaults.object(forKey: "crosspath.test"))
    }
}
