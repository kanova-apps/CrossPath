//
//  HybridMatchingServiceTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import XCTest
@testable import CrossPath

final class HybridMatchingServiceTests: XCTestCase {

    // MARK: - Identical Profiles

    @MainActor
    func testIdenticalProfiles() {

        let service = HybridMatchingService()

        let profile = UserProfile(
            name: "Alex",
            profession: "iOS Developer",
            bio: "Building mobile applications",
            interests: ["Swift", "AI"],
            intents: [.professional]
        )

        let result = service.match(
            currentUser: profile,
            nearbyUser: profile
        )

        XCTAssertEqual(result.score, 100)
        XCTAssertEqual(result.level, .excellent)
    }

    // MARK: - Complementary Profiles

    @MainActor
    func testFounderAndEngineer() {

        let service = HybridMatchingService()

        let first = UserProfile(
            name: "Alex",
            profession: "Startup Founder",
            interests: ["Startups", "AI"],
            intents: [.startup]
        )

        let second = UserProfile(
            name: "Sarah",
            profession: "Software Engineer",
            interests: ["Swift", "AI"],
            intents: [.startup]
        )

        let result = service.match(
            currentUser: first,
            nearbyUser: second
        )

        XCTAssertTrue(result.hasOpportunity)

        XCTAssertEqual(
            result.complementaryScore,
            95
        )

        XCTAssertGreaterThanOrEqual(
            result.score,
            result.ruleBasedScore
        )
    }

    // MARK: - Empty Profiles

    @MainActor
    func testEmptyProfiles() {

        let service = HybridMatchingService()

        let first = UserProfile(
            intents: []
        )

        let second = UserProfile(
            intents: []
        )

        let result = service.match(
            currentUser: first,
            nearbyUser: second
        )

        XCTAssertEqual(result.score, 0)

        XCTAssertFalse(result.hasOpportunity)
    }

    // MARK: - Shared Interests

    @MainActor
    func testSharedInterestsArePreserved() {

        let service = HybridMatchingService()

        let first = UserProfile(
            name: "Alex",
            interests: ["Swift", "AI"]
        )

        let second = UserProfile(
            name: "Sarah",
            interests: ["Swift", "Photography"]
        )

        let result = service.match(
            currentUser: first,
            nearbyUser: second
        )

        XCTAssertEqual(
            result.sharedInterests,
            ["Swift"]
        )
    }

    // MARK: - Shared Intents

    @MainActor
    func testSharedIntentsArePreserved() {

        let service = HybridMatchingService()

        let first = UserProfile(
            name: "Alex",
            intents: [.professional, .startup]
        )

        let second = UserProfile(
            name: "Sarah",
            intents: [.startup]
        )

        let result = service.match(
            currentUser: first,
            nearbyUser: second
        )

        XCTAssertEqual(
            result.sharedIntents,
            [.startup]
        )
    }

    // MARK: - Intent Restrictions

    @MainActor
    func testUnrelatedIntentPreventsOpportunity() {

        let service = HybridMatchingService()

        let first = UserProfile(
            name: "Alex",
            profession: "Founder",
            intents: [.friendship]
        )

        let second = UserProfile(
            name: "Sarah",
            profession: "Engineer",
            intents: [.startup]
        )

        let result = service.match(
            currentUser: first,
            nearbyUser: second
        )

        XCTAssertFalse(result.hasOpportunity)

        XCTAssertEqual(
            result.complementaryScore,
            0
        )

        XCTAssertEqual(
            result.complementaryBonus,
            0
        )
    }

    // MARK: - Score Consistency

    @MainActor
    func testMatchingIsSymmetric() {

        let service = HybridMatchingService()

        let first = UserProfile(
            name: "Alex",
            profession: "Founder",
            interests: ["AI", "Startups"]
        )

        let second = UserProfile(
            name: "Sarah",
            profession: "Software Engineer",
            interests: ["Swift", "AI"]
        )

        let forward = service.match(
            currentUser: first,
            nearbyUser: second
        )

        let reverse = service.match(
            currentUser: second,
            nearbyUser: first
        )

        XCTAssertEqual(
            forward.score,
            reverse.score
        )
    }

    @MainActor
    func testConvenienceMethod() {

        let service = HybridMatchingService()

        let first = UserProfile(
            name: "Alex",
            interests: ["Swift"]
        )

        let second = UserProfile(
            name: "Sarah",
            interests: ["Swift"]
        )

        let result = service.match(
            currentUser: first,
            nearbyUser: second
        )

        let score = service.calculateMatch(
            currentUser: first,
            nearbyUser: second
        )

        XCTAssertEqual(score, result.score)
    }
}
