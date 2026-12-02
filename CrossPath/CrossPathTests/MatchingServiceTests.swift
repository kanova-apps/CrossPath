//
//  MatchingServiceTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import XCTest
@testable import CrossPath

final class MatchingServiceTests: XCTestCase {

    private let service = MatchingService()

    func testIdenticalProfilesProduceFullMatch() {

        let first = UserProfile(
            name: "Alex",
            profession: "iOS Engineer",
            bio: "Building mobile applications using Swift",
            interests: ["Swift", "AI"],
            intents: [.professional]
        )

        let second = UserProfile(
            name: "Sarah",
            profession: "iOS Engineer",
            bio: "Building mobile applications using Swift",
            interests: ["Swift", "AI"],
            intents: [.professional]
        )

        XCTAssertEqual(
            service.calculateMatch(
                currentUser: first,
                nearbyUser: second
            ),
            100
        )
    }

    func testUnrelatedProfilesProduceZeroMatch() {

        let first = UserProfile(
            name: "Alex",
            profession: "Engineer",
            interests: ["Swift"],
            intents: [.professional]
        )

        let second = UserProfile(
            name: "Sarah",
            profession: "Designer",
            interests: ["Painting"],
            intents: [.sports]
        )

        XCTAssertEqual(
            service.calculateMatch(
                currentUser: first,
                nearbyUser: second
            ),
            0
        )
    }

    func testInterestMatchingIsCaseInsensitive() {

        let first = UserProfile(
            name: "Alex",
            interests: ["Swift", " AI "]
        )

        let second = UserProfile(
            name: "Sarah",
            interests: ["swift", "ai"]
        )

        XCTAssertEqual(
            service.commonInterests(first, second),
            ["ai", "swift"]
        )
    }

    func testProfileEncodingAndDecoding() throws {

        let profile = UserProfile(
            name: "Alex",
            profession: "Engineer",
            interests: ["AI"],
            intents: [.startup]
        )

        let data = try JSONEncoder().encode(profile)

        let decoded = try JSONDecoder().decode(
            UserProfile.self,
            from: data
        )

        XCTAssertEqual(profile, decoded)
    }
}
