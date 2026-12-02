import Foundation
import XCTest
@testable import CrossPath

final class PersistenceCorruptionTests: XCTestCase {
    @MainActor
    func testEncounter() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = EncounterStore(defaults: defaults)
        defaults.set(Data("bad".utf8), forKey: "crosspath.encounters")
        XCTAssertTrue(store.load().isEmpty)
    }

    @MainActor
    func testFavourite() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = FavouriteStore(defaults: defaults)
        defaults.set(Data("bad".utf8), forKey: "crosspath.favourites")
        XCTAssertTrue(store.load().isEmpty)
    }

    @MainActor
    func testBlockedProfile() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = BlockedProfileStore(defaults: defaults)
        defaults.set(Data("bad".utf8), forKey: "crosspath.blockedProfiles")
        XCTAssertTrue(store.load().isEmpty)
    }

}
