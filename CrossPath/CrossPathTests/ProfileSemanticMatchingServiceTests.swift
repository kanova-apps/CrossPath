//
//  ProfileSemanticMatchingServiceTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import XCTest
@testable import CrossPath

final class ProfileSemanticMatchingServiceTests: XCTestCase {

    @MainActor
    func testIdenticalProfiles() {

        let service = ProfileSemanticMatchingService()

        let profile = UserProfile(
            name: "Alex",
            profession: "iOS Developer",
            bio: "Building mobile applications",
            interests: ["Swift", "AI"]
        )

        let result = service.match(
            currentUser: profile,
            nearbyUser: profile
        )

        XCTAssertEqual(result.interestScore, 1)
        XCTAssertEqual(result.professionScore, 1)
        XCTAssertEqual(result.biographyScore, 1)
        XCTAssertEqual(result.score, 100)
    }

    @MainActor
    func testEmptyProfiles() {

        let service = ProfileSemanticMatchingService()

        let result = service.match(
            currentUser: UserProfile(),
            nearbyUser: UserProfile()
        )

        XCTAssertEqual(result, .zero)
    }

    @MainActor
    func testEmptyInterests() {

        let service = ProfileSemanticMatchingService()

        XCTAssertEqual(
            service.interestSimilarity(
                [],
                ["Swift"]
            ),
            0
        )
    }

    @MainActor
    func testIdenticalInterests() {

        let service = ProfileSemanticMatchingService()

        let score = service.interestSimilarity(
            ["Swift", "AI"],
            ["Swift", "AI"]
        )

        XCTAssertEqual(score, 1)
    }

    @MainActor
    func testInterestOrderDoesNotMatter() {

        let service = ProfileSemanticMatchingService()

        let score = service.interestSimilarity(
            ["Swift", "AI"],
            ["AI", "Swift"]
        )

        XCTAssertEqual(score, 1)
    }

    @MainActor
    func testDuplicateInterests() {

        let service = ProfileSemanticMatchingService()

        let score = service.interestSimilarity(
            ["Swift", "Swift", "AI"],
            ["Swift", "AI"]
        )

        XCTAssertEqual(score, 1)
    }

    @MainActor
    func testInterestNormalization() {

        let service = ProfileSemanticMatchingService()

        let score = service.interestSimilarity(
            [" SWIFT ", "Machine   Learning", ""],
            ["swift", "machine learning"]
        )

        XCTAssertEqual(score, 1)
    }

    @MainActor
    func testProfessionSimilarity() {

        let service = ProfileSemanticMatchingService()

        let score = service.professionSimilarity(
            "iOS Developer",
            "IOS DEVELOPER"
        )

        XCTAssertEqual(score, 1)
    }

    @MainActor
    func testBiographySimilarity() {

        let service = ProfileSemanticMatchingService()

        let score = service.biographySimilarity(
            "Building mobile applications",
            "Building mobile applications"
        )

        XCTAssertEqual(score, 1)
    }

    @MainActor
    func testWeightedInterestScore() {

        let service = ProfileSemanticMatchingService()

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

        XCTAssertEqual(result.interestScore, 1)
        XCTAssertEqual(result.professionScore, 0)
        XCTAssertEqual(result.biographyScore, 0)

        XCTAssertEqual(result.score, 50)
    }

    @MainActor
    func testWeightedProfessionScore() {

        let service = ProfileSemanticMatchingService()

        let first = UserProfile(
            name: "Alex",
            profession: "iOS Developer"
        )

        let second = UserProfile(
            name: "Sarah",
            profession: "iOS Developer"
        )

        let result = service.match(
            currentUser: first,
            nearbyUser: second
        )

        XCTAssertEqual(result.score, 30)
    }

    @MainActor
    func testWeightedBiographyScore() {

        let service = ProfileSemanticMatchingService()

        let first = UserProfile(
            name: "Alex",
            bio: "Building mobile applications"
        )

        let second = UserProfile(
            name: "Sarah",
            bio: "Building mobile applications"
        )

        let result = service.match(
            currentUser: first,
            nearbyUser: second
        )

        XCTAssertEqual(result.score, 20)
    }

    @MainActor
    func testSemanticScoreRange() {

        let service = ProfileSemanticMatchingService()

        let first = UserProfile(
            name: "Alex",
            profession: "Software Engineer",
            interests: ["Swift", "AI"]
        )

        let second = UserProfile(
            name: "Sarah",
            profession: "Photographer",
            interests: ["Travel", "Camera"]
        )

        let result = service.match(
            currentUser: first,
            nearbyUser: second
        )

        XCTAssertTrue(
            (0...1).contains(result.overallScore)
        )

        XCTAssertTrue(
            (0...100).contains(result.score)
        )
    }

    @MainActor
    func testMatchingIsSymmetric() {

        let service = ProfileSemanticMatchingService()

        let first = UserProfile(
            name: "Alex",
            profession: "iOS Developer",
            interests: ["Swift", "AI"]
        )

        let second = UserProfile(
            name: "Sarah",
            profession: "Mobile Engineer",
            interests: ["Programming", "Machine Learning"]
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
            forward.overallScore,
            reverse.overallScore,
            accuracy: 0.000001
        )
    }
}
