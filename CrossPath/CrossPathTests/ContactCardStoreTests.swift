import XCTest
@testable import CrossPath

@MainActor final class ContactCardStoreTests: XCTestCase {
    func testMigrationAndDeletion() throws {
        let id = UUID(), peer = UUID(), suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: root) }
        let card = ContactCard(email: "test@example.com")
        let key = "crosspath.contacts." + id.uuidString + "." + peer.uuidString
        defaults.set(try JSONEncoder().encode(card), forKey: key)
        let store = try ContactCardStore(localID: id, defaults: defaults, root: root)
        XCTAssertEqual(try store.load(peer: peer), card)
        XCTAssertNil(defaults.object(forKey: key))
        XCTAssertEqual(try store.load(peer: peer), card)
        try store.delete(peer: peer)
        XCTAssertTrue(try store.load(peer: peer).isEmpty)
    }
}
