//
//  HybridMatchCacheServiceTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import XCTest
@testable import CrossPath

final class HybridMatchCacheServiceTests: XCTestCase {

    @MainActor
    func testRepeatedMatchingUsesCache() {

        let service = HybridMatchCacheService()

        let current = UserProfile(
            name: "Alex",
            interests: ["Swift", "AI"]
        )

        let nearby = UserProfile(
            name: "Sarah",
            interests: ["Swift", "Photography"]
        )

        let first = service.match(
            currentUser: current,
            nearbyUser: nearby
        )

        let embeddingStatistics =
            service.embeddingStatistics

        let second = service.match(
            currentUser: current,
            nearbyUser: nearby
        )

        XCTAssertEqual(first, second)

        XCTAssertEqual(service.statistics.hits, 1)

        XCTAssertEqual(service.statistics.misses, 1)

        XCTAssertEqual(
            service.embeddingStatistics,
            embeddingStatistics
        )
    }

    @MainActor
    func testClearRemovesBothCacheLevels() {

        let service = HybridMatchCacheService()

        _ = service.match(
            currentUser: UserProfile(
                interests: ["Swift"]
            ),
            nearbyUser: UserProfile(
                interests: ["Programming"]
            )
        )

        service.clear()

        XCTAssertEqual(service.count, 0)

        XCTAssertEqual(
            service.statistics.totalRequests,
            0
        )

        XCTAssertEqual(
            service.embeddingStatistics.entryCount,
            0
        )

        XCTAssertEqual(
            service.embeddingStatistics.totalRequests,
            0
        )
    }

    @MainActor
    func testInvalidateProfile() {

        let service = HybridMatchCacheService()

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        _ = service.match(
            currentUser: current,
            nearbyUser: nearby
        )

        service.invalidate(
            profileID: nearby.id
        )

        XCTAssertEqual(service.count, 0)
    }
}
