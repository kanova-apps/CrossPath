//
//  ProfileMatchingSignatureTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import XCTest
@testable import CrossPath

final class ProfileMatchingSignatureTests: XCTestCase {

    func testIdenticalProfilesHaveSameSignature() {

        let profile = UserProfile(
            name: "Alex",
            profession: "Engineer"
        )

        XCTAssertEqual(
            ProfileMatchingSignature(profile: profile),
            ProfileMatchingSignature(profile: profile)
        )
    }

    func testNameChangeDoesNotAffectSignature() {

        let first = UserProfile(name: "Alex")

        var second = first

        second.name = "Alexander"

        XCTAssertEqual(
            ProfileMatchingSignature(profile: first),
            ProfileMatchingSignature(profile: second)
        )
    }

    func testAvailabilityDoesNotAffectSignature() {

        let first = UserProfile(name: "Alex")

        var second = first

        second.availability = UserAvailability()

        XCTAssertEqual(
            ProfileMatchingSignature(profile: first),
            ProfileMatchingSignature(profile: second)
        )
    }

    func testProfessionChangeAffectsSignature() {

        let first = UserProfile(
            profession: "Engineer"
        )

        var second = first

        second.profession = "Founder"

        XCTAssertNotEqual(
            ProfileMatchingSignature(profile: first),
            ProfileMatchingSignature(profile: second)
        )
    }

    func testBiographyChangeAffectsSignature() {

        let first = UserProfile(
            bio: "Building mobile applications"
        )

        var second = first

        second.bio = "Building AI applications"

        XCTAssertNotEqual(
            ProfileMatchingSignature(profile: first),
            ProfileMatchingSignature(profile: second)
        )
    }

    func testInterestChangeAffectsSignature() {

        let first = UserProfile(
            interests: ["Swift"]
        )

        var second = first

        second.interests.append("AI")

        XCTAssertNotEqual(
            ProfileMatchingSignature(profile: first),
            ProfileMatchingSignature(profile: second)
        )
    }

    func testIntentChangeAffectsSignature() {

        let first = UserProfile(
            intents: [.professional]
        )

        var second = first

        second.intents = [.startup]

        XCTAssertNotEqual(
            ProfileMatchingSignature(profile: first),
            ProfileMatchingSignature(profile: second)
        )
    }

    func testDifferentProfileIDsHaveDifferentSignatures() {

        let first = UserProfile(name: "Alex")

        let second = UserProfile(name: "Alex")

        XCTAssertNotEqual(
            ProfileMatchingSignature(profile: first),
            ProfileMatchingSignature(profile: second)
        )
    }
}
