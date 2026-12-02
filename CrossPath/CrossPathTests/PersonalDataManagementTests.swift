import XCTest
@testable import CrossPath

@MainActor final class PersonalDataManagementTests: XCTestCase {
    func testExportAndDeletionScope() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: root) }
        defaults.set("profile", forKey: "crosspath.test")
        defaults.set("keep", forKey: "unrelated")
        let directory = root.appendingPathComponent("Connections")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: directory.appendingPathComponent("test.json"))
        let service = try PersonalDataService(defaults: defaults, root: root)
        let exported = try XCTUnwrap(PropertyListSerialization.propertyList(from: service.exportData(), options: [], format: nil) as? [String: Any])
        let values = try XCTUnwrap(exported["preferences"] as? [String: Any])
        XCTAssertEqual(values["crosspath.test"] as? String, "profile")
        XCTAssertNil(values["unrelated"])
        var deletedKeys = false
        try service.deleteStoredData { deletedKeys = true }
        XCTAssertTrue(deletedKeys)
        XCTAssertNil(defaults.object(forKey: "crosspath.test"))
        XCTAssertEqual(defaults.string(forKey: "unrelated"), "keep")
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
    }
}
