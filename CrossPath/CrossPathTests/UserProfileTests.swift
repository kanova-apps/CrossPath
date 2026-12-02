import Foundation
import XCTest
@testable import CrossPath

final class UserProfileTests: XCTestCase {
    func testDefaults() throws {
        let p = UserProfile()
        XCTAssertFalse(p.isValid)
        XCTAssertEqual(p.intents, [.professional])
        XCTAssertNil(p.availability)
        XCTAssertTrue(p.interests.isEmpty)
    }

    func testInvalidNames() throws {
        for name in ["", " ", "\n\t"] { XCTAssertFalse(UserProfile(name: name).isValid) }
    }

    func testValidNames() throws {
        XCTAssertTrue(UserProfile(name: "  Alex  ").isValid)
    }

    func testInitials() throws {
        for (name, expected) in [("", ""), ("alex", "A"), ("  alex   roberts ", "AR"), ("Alex John Roberts", "AJ")] { XCTAssertEqual(UserProfile(name: name).initials, expected) }
    }

    func testIdentity() throws {
        var p = UserProfile()
        let id = p.id
        XCTAssertNotEqual(id, UserProfile().id)
        p.name = "Alex"
        XCTAssertEqual(p.id, id)
    }

    func testRoundTrip() throws {
        let p = UserProfile(name: "Alex", interests: ["Swift"], availability: UserAvailability(status: .networking, expiresAt: nil))
        XCTAssertEqual(try JSONDecoder().decode(UserProfile.self, from: JSONEncoder().encode(p)), p)
    }

    func testInvalidJSON() throws {
        XCTAssertThrowsError(try JSONDecoder().decode(UserProfile.self, from: Data("bad".utf8)))
    }

    func testAvailability() throws {
        XCTAssertEqual(UserProfile().currentAvailability.effectiveStatus, .busy)
        let active = UserAvailability(status: .networking, message: "Hello", expiresAt: .now.addingTimeInterval(3600))
        XCTAssertTrue(active.isAvailable)
        XCTAssertEqual(active.effectiveMessage, "Hello")
        let expired = UserAvailability(status: .networking, message: "Hello", expiresAt: .distantPast)
        XCTAssertFalse(expired.isAvailable)
        XCTAssertEqual(expired.effectiveStatus, .busy)
        XCTAssertEqual(expired.effectiveMessage, "")
    }

    func testProximityBoundaries() throws {
        let cases: [(Int, NearbyUser.Proximity)] = [(-55, .immediate), (-56, .near), (-70, .near), (-71, .far)]
        for (rssi, expected) in cases { XCTAssertEqual(NearbyUser(id: UUID(), profile: UserProfile(), rssi: rssi).proximity, expected) }
    }

}
