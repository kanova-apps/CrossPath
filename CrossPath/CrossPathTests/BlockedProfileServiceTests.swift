import Foundation
import XCTest
@testable import CrossPath

final class BlockedProfileServiceTests: XCTestCase {
    @MainActor
    func testBlock() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = BlockedProfileStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = BlockedProfileService(store: store)
        XCTAssertTrue(service.block(profile))
        XCTAssertTrue(service.isBlocked(profile.id))
    }

    @MainActor
    func testDuplicate() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = BlockedProfileStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = BlockedProfileService(store: store)
        XCTAssertTrue(service.block(profile))
        XCTAssertTrue(service.block(profile))
        XCTAssertEqual(service.blockedProfiles.count, 1)
    }

    @MainActor
    func testFilter() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = BlockedProfileStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = BlockedProfileService(store: store)
        XCTAssertTrue(service.block(profile))
        let other = NearbyUser(id: UUID(), profile: UserProfile(name: "Other"), rssi: -60)
        XCTAssertEqual(service.filter([user, other]), [other])
    }

    @MainActor
    func testUnblock() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = BlockedProfileStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = BlockedProfileService(store: store)
        XCTAssertTrue(service.block(profile))
        XCTAssertTrue(service.unblock(profile.id))
        XCTAssertFalse(service.isBlocked(profile.id))
        XCTAssertTrue(store.load().isEmpty)
    }

    @MainActor
    func testUnblockMissing() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = BlockedProfileStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = BlockedProfileService(store: store)
        XCTAssertTrue(service.unblock(profile.id))
    }

    @MainActor
    func testPersistence() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = BlockedProfileStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = BlockedProfileService(store: store)
        XCTAssertTrue(service.block(profile))
        XCTAssertTrue(BlockedProfileService(store: store).isBlocked(profile.id))
    }

}
