import Foundation
import XCTest
@testable import CrossPath

final class ProfileStoreTests: XCTestCase {
    @MainActor
    func testEmpty() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = ProfileStore(defaults: defaults)
        XCTAssertFalse(store.load().isValid)
    }

    @MainActor
    func testSaveLoad() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = ProfileStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        XCTAssertTrue(store.save(profile))
        XCTAssertEqual(ProfileStore(defaults: defaults).load(), profile)
    }

    @MainActor
    func testOverwrite() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = ProfileStore(defaults: defaults)
        var p = UserProfile(name: "Alex")
        XCTAssertTrue(store.save(p))
        p.name = "New"
        XCTAssertTrue(store.save(p))
        XCTAssertEqual(store.load(), p)
    }

    @MainActor
    func testDelete() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = ProfileStore(defaults: defaults)
        XCTAssertTrue(store.save(UserProfile(name: "Alex")))
        store.delete()
        XCTAssertFalse(store.load().isValid)
    }

    @MainActor
    func testCorruption() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = ProfileStore(defaults: defaults)
        defaults.set(Data("bad".utf8), forKey: "crosspath.user.profile")
        XCTAssertFalse(store.load().isValid)
    }

}
