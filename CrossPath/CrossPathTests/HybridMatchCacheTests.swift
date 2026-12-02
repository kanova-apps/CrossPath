//
//  HybridMatchCacheTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import XCTest
@testable import CrossPath

final class HybridMatchCacheTests: XCTestCase {

    // MARK: - Fixtures

    private func makeResult(
        score: Int = 80
    ) -> HybridMatchResult {

        HybridMatchResult(
            ruleBasedResult: MatchResult(
                score: score,
                interestScore: 0,
                intentScore: 0,
                professionScore: 0,
                biographyScore: 0,
                sharedInterests: [],
                sharedIntents: [],
                reasons: []
            ),
            semanticResult: .zero,
            complementaryResult: .zero,
            semanticBonus: 0,
            complementaryBonus: 0,
            score: score
        )
    }

    // MARK: - Cache Hit

    func testRepeatedMatchUsesCache() {

        var cache = HybridMatchCache()

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        var loadCount = 0

        let first = cache.match(
            currentUser: current,
            nearbyUser: nearby
        ) {

            loadCount += 1

            return makeResult(score: 80)
        }

        let second = cache.match(
            currentUser: current,
            nearbyUser: nearby
        ) {

            loadCount += 1

            return makeResult(score: 90)
        }

        XCTAssertEqual(first, second)

        XCTAssertEqual(loadCount, 1)

        XCTAssertEqual(cache.statistics.hits, 1)

        XCTAssertEqual(cache.statistics.misses, 1)
    }

    // MARK: - Unrelated Changes

    func testNameChangeUsesCachedResult() {

        var cache = HybridMatchCache()

        let current = UserProfile(name: "Alex")

        var nearby = UserProfile(name: "Sarah")

        let first = cache.match(
            currentUser: current,
            nearbyUser: nearby
        ) {

            makeResult()
        }

        nearby.name = "Sarah Mitchell"

        let second = cache.match(
            currentUser: current,
            nearbyUser: nearby
        ) {

            XCTFail("Expected cached result")

            return makeResult()
        }

        XCTAssertEqual(first, second)
    }

    func testAvailabilityChangeUsesCachedResult() {

        var cache = HybridMatchCache()

        let current = UserProfile(name: "Alex")

        var nearby = UserProfile(name: "Sarah")

        _ = cache.match(
            currentUser: current,
            nearbyUser: nearby
        ) {

            makeResult()
        }

        nearby.availability = UserAvailability()

        _ = cache.match(
            currentUser: current,
            nearbyUser: nearby
        ) {

            XCTFail("Availability should not invalidate matching")

            return makeResult()
        }

        XCTAssertEqual(cache.statistics.hits, 1)
    }

    // MARK: - Nearby Profile Changes

    func testNearbyInterestChangeInvalidatesResult() {

        var cache = HybridMatchCache()

        let current = UserProfile(name: "Alex")

        var nearby = UserProfile(
            interests: ["Swift"]
        )

        _ = cache.match(
            currentUser: current,
            nearbyUser: nearby
        ) {

            makeResult(score: 60)
        }

        nearby.interests.append("AI")

        let result = cache.match(
            currentUser: current,
            nearbyUser: nearby
        ) {

            makeResult(score: 90)
        }

        XCTAssertEqual(result.score, 90)

        XCTAssertEqual(cache.statistics.misses, 2)

        XCTAssertEqual(cache.count, 1)
    }

    func testNearbyChangeDoesNotInvalidateOtherProfiles() {

        var cache = HybridMatchCache()

        let current = UserProfile(name: "Alex")

        var first = UserProfile(name: "Sarah")

        let second = UserProfile(name: "James")

        _ = cache.match(
            currentUser: current,
            nearbyUser: first
        ) {

            makeResult()
        }

        _ = cache.match(
            currentUser: current,
            nearbyUser: second
        ) {

            makeResult()
        }

        first.profession = "Founder"

        _ = cache.match(
            currentUser: current,
            nearbyUser: first
        ) {

            makeResult(score: 90)
        }

        _ = cache.match(
            currentUser: current,
            nearbyUser: second
        ) {

            XCTFail("Other profile should remain cached")

            return makeResult()
        }

        XCTAssertEqual(cache.count, 2)

        XCTAssertEqual(cache.statistics.hits, 1)
    }

    // MARK: - Current Profile Changes

    func testCurrentProfileChangeInvalidatesAllResults() {

        var cache = HybridMatchCache()

        var current = UserProfile(name: "Alex")

        let first = UserProfile(name: "Sarah")

        let second = UserProfile(name: "James")

        for nearby in [first, second] {

            _ = cache.match(
                currentUser: current,
                nearbyUser: nearby
            ) {

                makeResult()
            }
        }

        XCTAssertEqual(cache.count, 2)

        current.interests.append("AI")

        _ = cache.match(
            currentUser: current,
            nearbyUser: first
        ) {

            makeResult(score: 90)
        }

        XCTAssertEqual(cache.count, 1)

        XCTAssertEqual(cache.statistics.misses, 3)
    }

    // MARK: - Explicit Invalidation

    func testInvalidateProfile() {

        var cache = HybridMatchCache()

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        _ = cache.match(
            currentUser: current,
            nearbyUser: nearby
        ) {

            makeResult()
        }

        cache.invalidate(
            profileID: nearby.id
        )

        XCTAssertEqual(cache.count, 0)
    }

    func testRetainProfiles() {

        var cache = HybridMatchCache()

        let current = UserProfile(name: "Alex")

        let first = UserProfile(name: "Sarah")

        let second = UserProfile(name: "James")

        for nearby in [first, second] {

            _ = cache.match(
                currentUser: current,
                nearbyUser: nearby
            ) {

                makeResult()
            }
        }

        cache.retainProfiles([first.id])

        XCTAssertEqual(cache.count, 1)

        _ = cache.match(
            currentUser: current,
            nearbyUser: first
        ) {

            XCTFail("Retained profile should remain cached")

            return makeResult()
        }
    }

    // MARK: - Capacity

    func testMaximumCapacity() {

        var cache = HybridMatchCache(
            capacity: 3
        )

        let current = UserProfile(name: "Alex")

        for index in 0..<10 {

            let nearby = UserProfile(
                name: "User \(index)"
            )

            _ = cache.match(
                currentUser: current,
                nearbyUser: nearby
            ) {

                makeResult()
            }
        }

        XCTAssertEqual(cache.count, 3)

        XCTAssertEqual(
            cache.statistics.evictions,
            7
        )
    }

    func testLeastRecentlyUsedEviction() {

        var cache = HybridMatchCache(
            capacity: 2
        )

        let current = UserProfile(name: "Alex")

        let first = UserProfile(name: "Sarah")

        let second = UserProfile(name: "James")

        let third = UserProfile(name: "David")

        for nearby in [first, second, first, third] {

            _ = cache.match(
                currentUser: current,
                nearbyUser: nearby
            ) {

                makeResult()
            }
        }

        _ = cache.match(
            currentUser: current,
            nearbyUser: first
        ) {

            XCTFail("First profile should remain cached")

            return makeResult()
        }

        var reloaded = false

        _ = cache.match(
            currentUser: current,
            nearbyUser: second
        ) {

            reloaded = true

            return makeResult()
        }

        XCTAssertTrue(reloaded)
    }

    // MARK: - Statistics

    func testHitRate() {

        var cache = HybridMatchCache()

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        for _ in 0..<4 {

            _ = cache.match(
                currentUser: current,
                nearbyUser: nearby
            ) {

                makeResult()
            }
        }

        XCTAssertEqual(cache.statistics.hits, 3)

        XCTAssertEqual(cache.statistics.misses, 1)

        XCTAssertEqual(
            cache.statistics.hitRate,
            0.75,
            accuracy: 0.000001
        )
    }

    // MARK: - Clear

    func testClearCache() {

        var cache = HybridMatchCache()

        _ = cache.match(
            currentUser: UserProfile(name: "Alex"),
            nearbyUser: UserProfile(name: "Sarah")
        ) {

            makeResult()
        }

        cache.clear()

        XCTAssertEqual(cache.count, 0)

        XCTAssertEqual(cache.statistics.hits, 0)

        XCTAssertEqual(cache.statistics.misses, 0)

        XCTAssertEqual(cache.statistics.evictions, 0)
    }
}
