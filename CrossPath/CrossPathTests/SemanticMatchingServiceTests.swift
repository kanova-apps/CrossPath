//
//  SemanticMatchingServiceTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import XCTest
@testable import CrossPath

final class SemanticMatchingServiceTests: XCTestCase {

    @MainActor
    func testIdenticalText() {

        let service = SemanticMatchingService()

        let score = service.similarity(
            between: "Swift",
            and: "Swift"
        )

        XCTAssertEqual(score, 1)
    }

    @MainActor
    func testCaseInsensitiveSimilarity() {

        let service = SemanticMatchingService()

        let score = service.similarity(
            between: "Swift",
            and: "SWIFT"
        )

        XCTAssertEqual(score, 1)
    }

    @MainActor
    func testWhitespaceNormalization() {

        let service = SemanticMatchingService()

        let score = service.similarity(
            between: "  Machine   Learning ",
            and: "machine learning"
        )

        XCTAssertEqual(score, 1)
    }

    @MainActor
    func testEmptyText() {

        let service = SemanticMatchingService()

        let score = service.similarity(
            between: "",
            and: "Swift"
        )

        XCTAssertEqual(score, 0)
    }

    @MainActor
    func testBothTextsEmpty() {

        let service = SemanticMatchingService()

        let score = service.similarity(
            between: "",
            and: ""
        )

        XCTAssertEqual(score, 0)
    }

    @MainActor
    func testWhitespaceOnlyText() {

        let service = SemanticMatchingService()

        let score = service.similarity(
            between: "   ",
            and: "Swift"
        )

        XCTAssertEqual(score, 0)
    }

    @MainActor
    func testSimilarityIsWithinValidRange() throws {

        let service = SemanticMatchingService()

        try XCTSkipUnless(service.isAvailable)

        let score = service.similarity(
            between: "Software Engineer",
            and: "iOS Developer"
        )

        XCTAssertGreaterThanOrEqual(score, 0)

        XCTAssertLessThanOrEqual(score, 1)

        XCTAssertTrue(score.isFinite)
    }

    @MainActor
    func testSimilarityIsSymmetric() throws {

        let service = SemanticMatchingService()

        try XCTSkipUnless(service.isAvailable)

        let first = service.similarity(
            between: "Programming",
            and: "Software Development"
        )

        let second = service.similarity(
            between: "Software Development",
            and: "Programming"
        )

        XCTAssertEqual(
            first,
            second,
            accuracy: 0.000001
        )
    }

    @MainActor
    func testSemanticMatchingExamples() throws {

        let service = SemanticMatchingService()

        try XCTSkipUnless(service.isAvailable)

        let examples = [
            ("Swift Developer", "iOS Engineer"),
            ("AI", "Machine Learning"),
            ("Photography", "Camera"),
            ("Running", "Fitness"),
            ("Cooking", "Programming")
        ]

        for (first, second) in examples {

            let score = service.similarity(
                between: first,
                and: second
            )

            print(
                "\(first) ↔ \(second): \(score)"
            )

            XCTAssertTrue((0...1).contains(score))
        }
    }
    
    @MainActor
    func testRepeatedSimilarityUsesCache() throws {

        let service = SemanticMatchingService()

        try XCTSkipUnless(service.isAvailable)

        let first = service.similarity(
            between: "computer",
            and: "technology"
        )

        let initialStatistics = service.cacheStatistics

        let second = service.similarity(
            between: "computer",
            and: "technology"
        )

        let finalStatistics = service.cacheStatistics

        XCTAssertEqual(
            first,
            second,
            accuracy: 0.000001
        )

        XCTAssertGreaterThan(
            finalStatistics.hits,
            initialStatistics.hits
        )

        XCTAssertEqual(
            finalStatistics.misses,
            initialStatistics.misses
        )
    }

    @MainActor
    func testExactMatchDoesNotRequireEmbedding() {

        let service = SemanticMatchingService()

        let score = service.similarity(
            between: "Swift",
            and: "swift"
        )

        XCTAssertEqual(score, 1)

        XCTAssertEqual(
            service.cacheStatistics.totalRequests,
            0
        )
    }

    @MainActor
    func testClearEmbeddingCache() {

        let service = SemanticMatchingService()

        _ = service.similarity(
            between: "computer",
            and: "technology"
        )

        service.clearCache()

        XCTAssertEqual(
            service.cacheStatistics.entryCount,
            0
        )

        XCTAssertEqual(
            service.cacheStatistics.totalRequests,
            0
        )
    }
}
