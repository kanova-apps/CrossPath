import Foundation
import XCTest
@testable import CrossPath

final class FavouriteServiceTests: XCTestCase {
    @MainActor
    func testAdd() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = FavouriteStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = FavouriteService(store: store)
        let favourite = FavouriteProfile(user: user)
        XCTAssertTrue(service.add(favourite))
        XCTAssertTrue(service.isFavourite(profile.id))
        XCTAssertEqual(service.favourite(for: profile.id), favourite)
    }

    @MainActor
    func testDuplicate() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = FavouriteStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = FavouriteService(store: store)
        let favourite = FavouriteProfile(user: user)
        XCTAssertTrue(service.add(favourite))
        XCTAssertTrue(service.add(favourite))
        XCTAssertEqual(service.favourites.count, 1)
    }

    @MainActor
    func testToggle() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = FavouriteStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = FavouriteService(store: store)
        let favourite = FavouriteProfile(user: user)
        XCTAssertTrue(service.toggle(favourite))
        XCTAssertTrue(service.toggle(favourite))
        XCTAssertFalse(service.isFavourite(profile.id))
    }

    @MainActor
    func testRemoveMissing() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = FavouriteStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = FavouriteService(store: store)
        let favourite = FavouriteProfile(user: user)
        XCTAssertTrue(service.remove(profile.id))
    }

    @MainActor
    func testUpdate() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = FavouriteStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = FavouriteService(store: store)
        let favourite = FavouriteProfile(user: user)
        XCTAssertTrue(service.add(favourite))
        var changed = user
        changed.matchScore = 95
        changed.lastSeen = user.lastSeen.addingTimeInterval(1)
        service.update([changed])
        service.flush()
        XCTAssertEqual(store.load().first?.matchScore, 95)
        XCTAssertEqual(store.load().first?.savedAt, favourite.savedAt)
    }

    @MainActor
    func testIgnoreOlder() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = FavouriteStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = FavouriteService(store: store)
        let favourite = FavouriteProfile(user: user)
        XCTAssertTrue(service.add(favourite))
        var old = user
        old.lastSeen = .distantPast
        old.matchScore = 0
        service.update([old])
        XCTAssertEqual(service.favourites.first, favourite)
    }

    @MainActor
    func testNoAutoSave() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = FavouriteStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = FavouriteService(store: store)
        let favourite = FavouriteProfile(user: user)
        service.update([user])
        XCTAssertTrue(service.favourites.isEmpty)
    }

    @MainActor
    func testPersistence() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = FavouriteStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = FavouriteService(store: store)
        let favourite = FavouriteProfile(user: user)
        XCTAssertTrue(service.add(favourite))
        XCTAssertEqual(FavouriteService(store: store).favourites, [favourite])
    }

    @MainActor
    func testClear() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = FavouriteStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = FavouriteService(store: store)
        let favourite = FavouriteProfile(user: user)
        XCTAssertTrue(service.add(favourite))
        service.clear()
        XCTAssertTrue(store.load().isEmpty)
    }

    @MainActor
    func testLimit() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = FavouriteStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = FavouriteService(store: store)
        let favourite = FavouriteProfile(user: user)
        let items = (0..<500).map { i in FavouriteProfile(profile: UserProfile(name: "User \(i)"), matchScore: 0, lastSeenAt: .now) }
        XCTAssertTrue(store.save(items))
        let full = FavouriteService(store: store)
        XCTAssertFalse(full.add(favourite))
        XCTAssertEqual(full.favourites.count, 500)
    }

}
