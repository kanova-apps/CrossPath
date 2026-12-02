//
//  MatchingRequestSignatureTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import XCTest
@testable import CrossPath

final class MatchingRequestSignatureTests: XCTestCase {

    func testProfileOrderDoesNotAffectSignature() {

        let current = UserProfile(name: "Alex")

        let first = UserProfile(name: "Sarah")

        let second = UserProfile(name: "James")

        XCTAssertEqual(
            MatchingRequestSignature(
                currentUser: current,
                nearbyUsers: [first, second]
            ),
            MatchingRequestSignature(
                currentUser: current,
                nearbyUsers: [second, first]
            )
        )
    }

    func testDuplicateProfilesAreIgnored() {

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        XCTAssertEqual(
            MatchingRequestSignature(
                currentUser: current,
                nearbyUsers: [nearby]
            ),
            MatchingRequestSignature(
                currentUser: current,
                nearbyUsers: [nearby, nearby]
            )
        )
    }

    func testCurrentUserIsExcluded() {

        let current = UserProfile(name: "Alex")

        XCTAssertEqual(
            MatchingRequestSignature(
                currentUser: current,
                nearbyUsers: [current]
            ),
            MatchingRequestSignature(
                currentUser: current,
                nearbyUsers: []
            )
        )
    }

    func testNewNearbyUserChangesSignature() {

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        XCTAssertNotEqual(
            MatchingRequestSignature(
                currentUser: current,
                nearbyUsers: []
            ),
            MatchingRequestSignature(
                currentUser: current,
                nearbyUsers: [nearby]
            )
        )
    }

    func testNameChangeDoesNotAffectSignature() {

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        var updated = nearby

        updated.name = "Sarah Mitchell"

        XCTAssertEqual(
            MatchingRequestSignature(
                currentUser: current,
                nearbyUsers: [nearby]
            ),
            MatchingRequestSignature(
                currentUser: current,
                nearbyUsers: [updated]
            )
        )
    }

    func testInterestChangeAffectsSignature() {

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(
            interests: ["Swift"]
        )

        var updated = nearby

        updated.interests.append("AI")

        XCTAssertNotEqual(
            MatchingRequestSignature(
                currentUser: current,
                nearbyUsers: [nearby]
            ),
            MatchingRequestSignature(
                currentUser: current,
                nearbyUsers: [updated]
            )
        )
    }

    func testCurrentProfileChangeAffectsSignature() {

        let current = UserProfile(
            profession: "Engineer"
        )

        var updated = current

        updated.profession = "Founder"

        let nearby = UserProfile(name: "Sarah")

        XCTAssertNotEqual(
            MatchingRequestSignature(
                currentUser: current,
                nearbyUsers: [nearby]
            ),
            MatchingRequestSignature(
                currentUser: updated,
                nearbyUsers: [nearby]
            )
        )
    }
}
