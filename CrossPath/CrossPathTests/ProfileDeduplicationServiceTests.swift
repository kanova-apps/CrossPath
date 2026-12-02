import Foundation
import XCTest
@testable import CrossPath

final class ProfileDeduplicationServiceTests: XCTestCase {
    func testEmpty() throws {
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = ProfileDeduplicationService()
        XCTAssertTrue(service.deduplicate([]).isEmpty)
    }

    func testStrongest() throws {
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = ProfileDeduplicationService()
        let strong = NearbyUser(id: UUID(), profile: profile, rssi: -40)
        XCTAssertEqual(service.deduplicate([user, strong]), [strong])
    }

    func testNewestTie() throws {
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = ProfileDeduplicationService()
        let newer = NearbyUser(id: UUID(), profile: profile, rssi: user.rssi, lastSeen: user.lastSeen.addingTimeInterval(1))
        XCTAssertEqual(service.deduplicate([newer, user]), [newer])
    }

    func testStableTie() throws {
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = ProfileDeduplicationService()
        let other = NearbyUser(id: UUID(), profile: profile, rssi: user.rssi, lastSeen: user.lastSeen)
        let expected = user.id.uuidString < other.id.uuidString ? user : other
        XCTAssertEqual(service.deduplicate([other, user]), [expected])
    }

    func testDistinctProfiles() throws {
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let user = NearbyUser(id: UUID(), profile: profile, rssi: -60, matchScore: 80)
        let service = ProfileDeduplicationService()
        let other = NearbyUser(id: UUID(), profile: UserProfile(name: profile.name), rssi: -60)
        XCTAssertEqual(service.deduplicate([user, other]).count, 2)
    }

}
