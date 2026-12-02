import Foundation
import XCTest
@testable import CrossPath

final class DiscoveryFilterServiceTests: XCTestCase {
    func testDefault() throws {
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let other = NearbyUser(id: UUID(), profile: UserProfile(name: "Zoe", interests: ["Painting"], intents: [.sports], availability: UserAvailability(status: .networking, expiresAt: nil)), rssi: -40, lastSeen: user.lastSeen.addingTimeInterval(1), matchScore: 20)
        let service = DiscoveryFilterService()
        var filter = DiscoveryFilter.default
        XCTAssertEqual(service.apply(filter, to: [other, user], currentProfile: profile), [user, other])
    }

    func testIntent() throws {
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let other = NearbyUser(id: UUID(), profile: UserProfile(name: "Zoe", interests: ["Painting"], intents: [.sports], availability: UserAvailability(status: .networking, expiresAt: nil)), rssi: -40, lastSeen: user.lastSeen.addingTimeInterval(1), matchScore: 20)
        let service = DiscoveryFilterService()
        var filter = DiscoveryFilter.default
        filter.intent = .sports
        XCTAssertEqual(service.apply(filter, to: [user, other], currentProfile: profile), [other])
    }

    func testAvailability() throws {
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let other = NearbyUser(id: UUID(), profile: UserProfile(name: "Zoe", interests: ["Painting"], intents: [.sports], availability: UserAvailability(status: .networking, expiresAt: nil)), rssi: -40, lastSeen: user.lastSeen.addingTimeInterval(1), matchScore: 20)
        let service = DiscoveryFilterService()
        var filter = DiscoveryFilter.default
        filter.availability = .networking
        XCTAssertEqual(service.apply(filter, to: [user, other], currentProfile: profile), [other])
    }

    func testExpiredAvailability() throws {
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let other = NearbyUser(id: UUID(), profile: UserProfile(name: "Zoe", interests: ["Painting"], intents: [.sports], availability: UserAvailability(status: .networking, expiresAt: nil)), rssi: -40, lastSeen: user.lastSeen.addingTimeInterval(1), matchScore: 20)
        let service = DiscoveryFilterService()
        var filter = DiscoveryFilter.default
        var expired = other
        expired.profile.availability?.expiresAt = .distantPast
        filter.availability = .busy
        XCTAssertEqual(service.apply(filter, to: [expired], currentProfile: profile), [expired])
    }

    func testScore() throws {
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let other = NearbyUser(id: UUID(), profile: UserProfile(name: "Zoe", interests: ["Painting"], intents: [.sports], availability: UserAvailability(status: .networking, expiresAt: nil)), rssi: -40, lastSeen: user.lastSeen.addingTimeInterval(1), matchScore: 20)
        let service = DiscoveryFilterService()
        var filter = DiscoveryFilter.default
        filter.minimumMatchScore = 80
        XCTAssertEqual(service.apply(filter, to: [user, other], currentProfile: profile), [user])
    }

    func testProximity() throws {
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let other = NearbyUser(id: UUID(), profile: UserProfile(name: "Zoe", interests: ["Painting"], intents: [.sports], availability: UserAvailability(status: .networking, expiresAt: nil)), rssi: -40, lastSeen: user.lastSeen.addingTimeInterval(1), matchScore: 20)
        let service = DiscoveryFilterService()
        var filter = DiscoveryFilter.default
        filter.proximity = .immediate
        XCTAssertEqual(service.apply(filter, to: [user, other], currentProfile: profile), [other])
    }

    func testSharedInterests() throws {
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let other = NearbyUser(id: UUID(), profile: UserProfile(name: "Zoe", interests: ["Painting"], intents: [.sports], availability: UserAvailability(status: .networking, expiresAt: nil)), rssi: -40, lastSeen: user.lastSeen.addingTimeInterval(1), matchScore: 20)
        let service = DiscoveryFilterService()
        var filter = DiscoveryFilter.default
        filter.sharedInterestsOnly = true
        XCTAssertEqual(service.apply(filter, to: [user, other], currentProfile: profile), [user])
    }

    func testCombined() throws {
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let other = NearbyUser(id: UUID(), profile: UserProfile(name: "Zoe", interests: ["Painting"], intents: [.sports], availability: UserAvailability(status: .networking, expiresAt: nil)), rssi: -40, lastSeen: user.lastSeen.addingTimeInterval(1), matchScore: 20)
        let service = DiscoveryFilterService()
        var filter = DiscoveryFilter.default
        filter.intent = .sports
        filter.minimumMatchScore = 80
        XCTAssertTrue(service.apply(filter, to: [user, other], currentProfile: profile).isEmpty)
    }

    func testSortClosest() throws {
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let other = NearbyUser(id: UUID(), profile: UserProfile(name: "Zoe", interests: ["Painting"], intents: [.sports], availability: UserAvailability(status: .networking, expiresAt: nil)), rssi: -40, lastSeen: user.lastSeen.addingTimeInterval(1), matchScore: 20)
        let service = DiscoveryFilterService()
        var filter = DiscoveryFilter.default
        filter.sortOption = .closestFirst
        XCTAssertEqual(service.apply(filter, to: [user, other], currentProfile: profile), [other, user])
    }

    func testSortRecent() throws {
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let other = NearbyUser(id: UUID(), profile: UserProfile(name: "Zoe", interests: ["Painting"], intents: [.sports], availability: UserAvailability(status: .networking, expiresAt: nil)), rssi: -40, lastSeen: user.lastSeen.addingTimeInterval(1), matchScore: 20)
        let service = DiscoveryFilterService()
        var filter = DiscoveryFilter.default
        filter.sortOption = .recentlyDetected
        XCTAssertEqual(service.apply(filter, to: [user, other], currentProfile: profile), [other, user])
    }

    func testSortAlphabetical() throws {
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let other = NearbyUser(id: UUID(), profile: UserProfile(name: "Zoe", interests: ["Painting"], intents: [.sports], availability: UserAvailability(status: .networking, expiresAt: nil)), rssi: -40, lastSeen: user.lastSeen.addingTimeInterval(1), matchScore: 20)
        let service = DiscoveryFilterService()
        var filter = DiscoveryFilter.default
        filter.sortOption = .alphabetical
        XCTAssertEqual(service.apply(filter, to: [other, user], currentProfile: profile), [user, other])
    }

    func testReset() throws {
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let other = NearbyUser(id: UUID(), profile: UserProfile(name: "Zoe", interests: ["Painting"], intents: [.sports], availability: UserAvailability(status: .networking, expiresAt: nil)), rssi: -40, lastSeen: user.lastSeen.addingTimeInterval(1), matchScore: 20)
        let service = DiscoveryFilterService()
        var filter = DiscoveryFilter.default
        filter.intent = .sports
        filter.minimumMatchScore = 80
        XCTAssertEqual(filter.activeFilterCount, 2)
        filter.reset()
        XCTAssertEqual(filter, .default)
    }

}
