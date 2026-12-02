import Foundation
import XCTest
@testable import CrossPath

final class EncounterServiceTests: XCTestCase {
    @MainActor
    func testRecord() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = EncounterStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = EncounterService(store: store)
        service.record([user])
        XCTAssertEqual(service.encounters.first?.id, profile.id)
        XCTAssertEqual(service.encounters.first?.encounterCount, 1)
    }

    @MainActor
    func testRepeat() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = EncounterStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = EncounterService(store: store)
        service.record([user, user])
        XCTAssertEqual(service.encounters.count, 1)
        XCTAssertEqual(service.encounters.first?.encounterCount, 1)
    }

    @MainActor
    func testNewEncounter() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = EncounterStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = EncounterService(store: store)
        service.record([user])
        var later = user
        later.lastSeen = user.lastSeen.addingTimeInterval(1800)
        later.matchScore = 50
        service.record([later])
        XCTAssertEqual(service.encounters.first?.encounterCount, 2)
        XCTAssertEqual(service.encounters.first?.strongestMatchScore, 80)
    }

    @MainActor
    func testIgnoreOlder() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = EncounterStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = EncounterService(store: store)
        service.record([user])
        var old = user
        old.lastSeen = .distantPast
        service.record([old])
        XCTAssertEqual(service.encounters.first?.lastEncounterAt, user.lastSeen)
    }

    @MainActor
    func testRetention() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = EncounterStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = EncounterService(store: store)
        var old = user
        old.lastSeen = .now.addingTimeInterval(-32 * 86400)
        service.record([old])
        XCTAssertTrue(service.encounters.isEmpty)
    }

    @MainActor
    func testPersistence() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = EncounterStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = EncounterService(store: store)
        service.record([user])
        service.flush()
        XCTAssertEqual(EncounterService(store: store).encounters, service.encounters)
    }

    @MainActor
    func testRemove() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = EncounterStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = EncounterService(store: store)
        service.record([user])
        service.remove(profileID: profile.id)
        XCTAssertTrue(store.load().isEmpty)
    }

    @MainActor
    func testClear() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = EncounterStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = EncounterService(store: store)
        service.record([user])
        service.clear()
        XCTAssertTrue(service.encounters.isEmpty)
        XCTAssertTrue(store.load().isEmpty)
    }

    @MainActor
    func testLimit() throws {
        let name = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = EncounterStore(defaults: defaults)
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = EncounterService(store: store)
        let users = (0..<501).map { i in NearbyUser(id: UUID(), profile: UserProfile(name: "User \(i)"), rssi: -60) }
        service.record(users)
        XCTAssertEqual(service.encounters.count, 500)
    }

}
