//
//  IntelligentMatchingActorTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import XCTest
@testable import CrossPath

final class IntelligentMatchingActorTests: XCTestCase {

    // MARK: - Single Matching

    @MainActor
    func testSingleProfileMatching() async throws {

        let actor = IntelligentMatchingActor()

        let current = UserProfile(
            name: "Alex",
            profession: "Engineer",
            interests: ["Swift", "AI"]
        )

        let nearby = UserProfile(
            name: "Sarah",
            profession: "Founder",
            interests: ["AI"]
        )

        let result = try await actor.match(
            currentUser: current,
            nearbyUser: nearby
        )

        XCTAssertEqual(
            result.profileID,
            nearby.id
        )

        XCTAssertTrue(
            (0...100).contains(result.score)
        )

        XCTAssertTrue(result.hasOpportunity)
    }

    // MARK: - Signatures

    @MainActor
    func testMatchingSignatures() async throws {

        let actor = IntelligentMatchingActor()

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        let result = try await actor.match(
            currentUser: current,
            nearbyUser: nearby
        )

        XCTAssertEqual(
            result.currentSignature,
            ProfileMatchingSignature(profile: current)
        )

        XCTAssertEqual(
            result.nearbySignature,
            ProfileMatchingSignature(profile: nearby)
        )
    }

    // MARK: - Batch Matching

    @MainActor
    func testBatchMatching() async throws {

        let actor = IntelligentMatchingActor()

        let current = UserProfile(name: "Alex")

        let nearby = [

            UserProfile(name: "Sarah"),

            UserProfile(name: "James"),

            UserProfile(name: "David")
        ]

        let results = try await actor.match(
            currentUser: current,
            nearbyUsers: nearby
        )

        XCTAssertEqual(results.count, 3)

        XCTAssertEqual(
            Set(results.map(\.profileID)),
            Set(nearby.map(\.id))
        )
    }

    @MainActor
    func testEmptyBatch() async throws {

        let actor = IntelligentMatchingActor()

        let results = try await actor.match(
            currentUser: UserProfile(),
            nearbyUsers: []
        )

        XCTAssertTrue(results.isEmpty)
    }

    @MainActor
    func testBatchExcludesCurrentUser() async throws {

        let actor = IntelligentMatchingActor()

        let current = UserProfile(name: "Alex")

        let results = try await actor.match(
            currentUser: current,
            nearbyUsers: [current]
        )

        XCTAssertTrue(results.isEmpty)
    }

    @MainActor
    func testBatchRemovesDuplicateProfiles() async throws {

        let actor = IntelligentMatchingActor()

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        let results = try await actor.match(
            currentUser: current,
            nearbyUsers: [
                nearby,
                nearby,
                nearby
            ]
        )

        XCTAssertEqual(results.count, 1)
    }

    @MainActor
    func testBatchResultsAreSorted() async throws {

        let actor = IntelligentMatchingActor()

        let current = UserProfile(
            profession: "Engineer",
            interests: ["Swift", "AI"]
        )

        let nearby = [

            UserProfile(
                profession: "Photographer",
                interests: ["Travel"]
            ),

            UserProfile(
                profession: "Engineer",
                interests: ["Swift", "AI"]
            ),

            UserProfile(
                profession: "Founder",
                interests: ["AI"]
            )
        ]

        let results = try await actor.match(
            currentUser: current,
            nearbyUsers: nearby
        )

        let scores = results.map(\.score)

        XCTAssertEqual(
            scores,
            scores.sorted(by: >)
        )
    }

    // MARK: - Cache

    @MainActor
    func testRepeatedMatchingUsesCache() async throws {

        let actor = IntelligentMatchingActor()

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        _ = try await actor.match(
            currentUser: current,
            nearbyUser: nearby
        )

        _ = try await actor.match(
            currentUser: current,
            nearbyUser: nearby
        )

        let statistics = await actor.statistics()

        XCTAssertEqual(
            statistics.matchCache.hits,
            1
        )

        XCTAssertEqual(
            statistics.matchCache.misses,
            1
        )
    }

    @MainActor
    func testInvalidateProfile() async throws {

        let actor = IntelligentMatchingActor()

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        _ = try await actor.match(
            currentUser: current,
            nearbyUser: nearby
        )

        await actor.invalidate(
            profileID: nearby.id
        )

        let statistics = await actor.statistics()

        XCTAssertEqual(
            statistics.matchCache.entryCount,
            0
        )
    }

    @MainActor
    func testClearCache() async throws {

        let actor = IntelligentMatchingActor()

        _ = try await actor.match(
            currentUser: UserProfile(
                interests: ["Swift"]
            ),
            nearbyUser: UserProfile(
                interests: ["Programming"]
            )
        )

        await actor.clear()

        let statistics = await actor.statistics()

        XCTAssertEqual(
            statistics.matchCache.entryCount,
            0
        )

        XCTAssertEqual(
            statistics.embeddingCache.entryCount,
            0
        )
    }

    // MARK: - Concurrent Requests

    @MainActor
    func testConcurrentRequestsShareCache() async throws {

        let actor = IntelligentMatchingActor()

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        async let first = actor.match(
            currentUser: current,
            nearbyUser: nearby
        )

        async let second = actor.match(
            currentUser: current,
            nearbyUser: nearby
        )

        let results = try await (first, second)

        XCTAssertEqual(results.0, results.1)

        let statistics = await actor.statistics()

        XCTAssertEqual(
            statistics.matchCache.hits,
            1
        )

        XCTAssertEqual(
            statistics.matchCache.misses,
            1
        )
    }

    // MARK: - Cancellation

    @MainActor
    func testCancelledRequest() async {

        let actor = IntelligentMatchingActor()

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        let task = Task {

            withUnsafeCurrentTask {

                $0?.cancel()
            }

            return try await actor.match(
                currentUser: current,
                nearbyUser: nearby
            )
        }

        do {

            _ = try await task.value

            XCTFail("Expected CancellationError")

        } catch is CancellationError {

            // Expected result.

        } catch {

            XCTFail("Unexpected error: \(error)")
        }
    }

    // MARK: - Resource Management

    @MainActor
    func testMatchingAfterReleasingResources() async throws {

        let actor = IntelligentMatchingActor()

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        let first = try await actor.match(
            currentUser: current,
            nearbyUser: nearby
        )

        await actor.releaseResources()

        let second = try await actor.match(
            currentUser: current,
            nearbyUser: nearby
        )

        XCTAssertEqual(first, second)

        let statistics = await actor.statistics()

        XCTAssertEqual(
            statistics.matchCache.misses,
            1
        )
    }
    
    @MainActor
    func testBatchRemovesInactiveProfilesFromCache() async throws {

        let actor = IntelligentMatchingActor()

        let current = UserProfile(name: "Alex")

        let first = UserProfile(name: "Sarah")

        let second = UserProfile(name: "James")

        _ = try await actor.match(
            currentUser: current,
            nearbyUsers: [first, second]
        )

        let initialStatistics = await actor.statistics()

        XCTAssertEqual(
            initialStatistics.matchCache.entryCount,
            2
        )

        _ = try await actor.match(
            currentUser: current,
            nearbyUsers: [first]
        )

        let finalStatistics = await actor.statistics()

        XCTAssertEqual(
            finalStatistics.matchCache.entryCount,
            1
        )

        XCTAssertEqual(
            finalStatistics.matchCache.hits,
            1
        )
    }
}
