//
//  IntelligentMatchingStressTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import XCTest
import Foundation

@testable import CrossPath

final class IntelligentMatchingStressTests: XCTestCase {

    // MARK: - Helpers

    @MainActor
    private func makeProfiles(
        count: Int
    ) -> [UserProfile] {

        (0..<count).map { index in

            UserProfile(
                name: "User \(index)",
                profession: index.isMultiple(of: 2)
                    ? "Engineer"
                    : "Founder",
                interests: ["Swift", "AI"]
            )
        }
    }

    @MainActor
    private func waitForCompletion(
        _ coordinator: IntelligentMatchingCoordinator,
        timeout: TimeInterval = 10,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {

        let clock = ContinuousClock()

        let deadline = clock.now.advanced(
            by: .seconds(timeout)
        )

        while coordinator.isMatching {

            guard clock.now < deadline else {

                coordinator.cancel()

                XCTFail(
                    "Matching timed out.",
                    file: file,
                    line: line
                )

                return
            }

            try? await Task.sleep(
                for: .milliseconds(10)
            )
        }
    }
}

extension IntelligentMatchingStressTests {

    @MainActor
    func testOneThousandIdenticalRequests() async {

        let coordinator =
            IntelligentMatchingCoordinator()

        let current = UserProfile(name: "Alex")

        let profiles = makeProfiles(count: 20)

        var completionCount = 0

        var finalResults: [IntelligentMatchResult] = []

        for _ in 0..<1_000 {

            coordinator.match(
                currentUser: current,
                nearbyUsers: profiles
            ) { results in

                completionCount += 1

                finalResults = results
            }
        }

        XCTAssertEqual(
            coordinator.submittedRequestCount,
            1
        )

        XCTAssertEqual(
            coordinator.deduplicatedRequestCount,
            999
        )

        await waitForCompletion(coordinator)

        XCTAssertEqual(completionCount, 1)

        XCTAssertEqual(finalResults.count, 20)

        XCTAssertFalse(coordinator.isMatching)
    }
}

extension IntelligentMatchingStressTests {

    @MainActor
    func testRepeatedCompletedResultReuse() async {

        let coordinator =
            IntelligentMatchingCoordinator()

        let current = UserProfile(name: "Alex")

        let profiles = makeProfiles(count: 10)

        var initialResults: [IntelligentMatchResult] = []

        coordinator.match(
            currentUser: current,
            nearbyUsers: profiles
        ) { results in

            initialResults = results
        }

        await waitForCompletion(coordinator)

        XCTAssertEqual(initialResults.count, 10)

        var completionCount = 0

        for _ in 0..<500 {

            coordinator.match(
                currentUser: current,
                nearbyUsers: profiles
            ) { results in

                completionCount += 1

                XCTAssertEqual(
                    results,
                    initialResults
                )
            }
        }

        XCTAssertEqual(completionCount, 500)

        XCTAssertEqual(
            coordinator.submittedRequestCount,
            1
        )

        XCTAssertEqual(
            coordinator.reusedResultCount,
            500
        )

        XCTAssertFalse(coordinator.isMatching)
    }
}

extension IntelligentMatchingStressTests {

    @MainActor
    func testRapidProfileChangesUseLatestRequest() async {

        let coordinator =
            IntelligentMatchingCoordinator()

        let current = UserProfile(name: "Alex")

        var nearby = UserProfile(name: "Sarah")

        var completedVersions: [Int] = []

        var finalResults: [IntelligentMatchResult] = []

        for version in 0..<100 {

            nearby.interests = [
                "Interest \(version)"
            ]

            coordinator.match(
                currentUser: current,
                nearbyUsers: [nearby]
            ) { results in

                completedVersions.append(version)

                finalResults = results
            }
        }

        await waitForCompletion(coordinator)

        XCTAssertEqual(
            completedVersions,
            [99]
        )

        XCTAssertEqual(finalResults.count, 1)

        XCTAssertEqual(
            finalResults.first?.nearbySignature,
            ProfileMatchingSignature(profile: nearby)
        )

        XCTAssertFalse(coordinator.isMatching)
    }
}

extension IntelligentMatchingStressTests {

    @MainActor
    func testRapidNearbyMembershipChanges() async {

        let coordinator =
            IntelligentMatchingCoordinator()

        let current = UserProfile(name: "Alex")

        let profiles = makeProfiles(count: 50)

        var completionCount = 0

        var finalResults: [IntelligentMatchResult] = []

        for count in 1...50 {

            coordinator.match(
                currentUser: current,
                nearbyUsers: Array(
                    profiles.prefix(count)
                )
            ) { results in

                completionCount += 1

                finalResults = results
            }
        }

        await waitForCompletion(coordinator)

        XCTAssertEqual(completionCount, 1)

        XCTAssertEqual(finalResults.count, 50)

        XCTAssertEqual(
            Set(finalResults.map(\.profileID)),
            Set(profiles.map(\.id))
        )
    }
}

extension IntelligentMatchingStressTests {

    @MainActor
    func testOneHundredConcurrentActorRequests() async throws {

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

        let results = try await withThrowingTaskGroup(
            of: IntelligentMatchResult.self
        ) { group in

            for _ in 0..<100 {

                group.addTask {

                    try await actor.match(
                        currentUser: current,
                        nearbyUser: nearby
                    )
                }
            }

            var results: [IntelligentMatchResult] = []

            for try await result in group {

                results.append(result)
            }

            return results
        }

        XCTAssertEqual(results.count, 100)

        guard let first = results.first else {

            XCTFail("Expected matching results.")

            return
        }

        XCTAssertTrue(
            results.allSatisfy {
                $0 == first
            }
        )

        let statistics = await actor.statistics()

        XCTAssertEqual(
            statistics.matchCache.hits,
            99
        )

        XCTAssertEqual(
            statistics.matchCache.misses,
            1
        )

        XCTAssertEqual(
            statistics.matchCache.entryCount,
            1
        )
    }
}

extension IntelligentMatchingStressTests {

    @MainActor
    func testConcurrentDifferentProfiles() async throws {

        let actor = IntelligentMatchingActor(
            cacheCapacity: 200
        )

        let current = UserProfile(name: "Alex")

        let profiles = makeProfiles(count: 100)

        let results = try await withThrowingTaskGroup(
            of: IntelligentMatchResult.self
        ) { group in

            for profile in profiles {

                group.addTask {

                    try await actor.match(
                        currentUser: current,
                        nearbyUser: profile
                    )
                }
            }

            var results: [IntelligentMatchResult] = []

            for try await result in group {

                results.append(result)
            }

            return results
        }

        XCTAssertEqual(results.count, 100)

        XCTAssertEqual(
            Set(results.map(\.profileID)),
            Set(profiles.map(\.id))
        )

        let statistics = await actor.statistics()

        XCTAssertEqual(
            statistics.matchCache.entryCount,
            100
        )

        XCTAssertEqual(
            statistics.matchCache.misses,
            100
        )
    }
}

extension IntelligentMatchingStressTests {

    @MainActor
    func testRepeatedRequestCancellation() async {

        let coordinator =
            IntelligentMatchingCoordinator()

        let current = UserProfile(name: "Alex")

        let profiles = makeProfiles(count: 20)

        var cancelledCompletionCount = 0

        for _ in 0..<100 {

            coordinator.match(
                currentUser: current,
                nearbyUsers: profiles
            ) { _ in

                cancelledCompletionCount += 1
            }

            coordinator.cancel()

            XCTAssertFalse(
                coordinator.isMatching
            )
        }

        var finalResults: [IntelligentMatchResult] = []

        coordinator.match(
            currentUser: current,
            nearbyUsers: profiles
        ) { results in

            finalResults = results
        }

        await waitForCompletion(coordinator)

        XCTAssertEqual(
            cancelledCompletionCount,
            0
        )

        XCTAssertEqual(finalResults.count, 20)
    }
}

extension IntelligentMatchingStressTests {

    @MainActor
    func testConcurrentCancelledActorRequests() async throws {

        let actor = IntelligentMatchingActor()

        let current = UserProfile(name: "Alex")

        let profiles = makeProfiles(count: 50)

        let cancellationCount = try await withThrowingTaskGroup(
            of: Bool.self
        ) { group in

            for profile in profiles {

                group.addTask {

                    withUnsafeCurrentTask { task in

                        task?.cancel()
                    }

                    do {

                        _ = try await actor.match(
                            currentUser: current,
                            nearbyUser: profile
                        )

                        return false

                    } catch is CancellationError {

                        return true

                    } catch {

                        throw error
                    }
                }
            }

            var cancelled = 0

            for try await result in group {

                if result {

                    cancelled += 1
                }
            }

            return cancelled
        }

        XCTAssertEqual(cancellationCount, 50)

        let statistics = await actor.statistics()

        XCTAssertEqual(
            statistics.matchCache.entryCount,
            0
        )
    }
}

extension IntelligentMatchingStressTests {

    @MainActor
    func testClearDuringPendingMatching() async {

        let coordinator =
            IntelligentMatchingCoordinator()

        let current = UserProfile(name: "Alex")

        let profiles = makeProfiles(count: 50)

        var staleCompletionCount = 0

        coordinator.match(
            currentUser: current,
            nearbyUsers: profiles
        ) { _ in

            staleCompletionCount += 1
        }

        coordinator.clear()

        XCTAssertFalse(coordinator.isMatching)

        let statistics = await coordinator.statistics()

        XCTAssertEqual(
            statistics.matchCache.entryCount,
            0
        )

        XCTAssertEqual(
            statistics.embeddingCache.entryCount,
            0
        )

        XCTAssertEqual(
            coordinator.submittedRequestCount,
            0
        )

        XCTAssertEqual(staleCompletionCount, 0)

        var finalResults: [IntelligentMatchResult] = []

        coordinator.match(
            currentUser: current,
            nearbyUsers: profiles
        ) { results in

            finalResults = results
        }

        await waitForCompletion(coordinator)

        XCTAssertEqual(finalResults.count, 50)

        XCTAssertEqual(staleCompletionCount, 0)
    }
}

extension IntelligentMatchingStressTests {

    @MainActor
    func testRepeatedResourceReleaseAndRecovery() async {

        let coordinator =
            IntelligentMatchingCoordinator()

        let current = UserProfile(name: "Alex")

        let profiles = makeProfiles(count: 10)

        for _ in 0..<10 {

            var results: [IntelligentMatchResult] = []

            coordinator.match(
                currentUser: current,
                nearbyUsers: profiles
            ) {

                results = $0
            }

            await waitForCompletion(coordinator)

            XCTAssertEqual(results.count, 10)

            coordinator.releaseResources()

            XCTAssertFalse(coordinator.isMatching)

            let statistics =
                await coordinator.statistics()

            XCTAssertEqual(
                statistics.matchCache.entryCount,
                0
            )

            XCTAssertEqual(
                statistics.embeddingCache.entryCount,
                0
            )
        }
    }
}


extension IntelligentMatchingStressTests {

    @MainActor
    func testRepeatedProfileInvalidation() async {

        let coordinator =
            IntelligentMatchingCoordinator()

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        for _ in 0..<20 {

            var results: [IntelligentMatchResult] = []

            coordinator.match(
                currentUser: current,
                nearbyUsers: [nearby]
            ) {

                results = $0
            }

            await waitForCompletion(coordinator)

            XCTAssertEqual(results.count, 1)

            coordinator.invalidate(
                profileID: nearby.id
            )

            let statistics =
                await coordinator.statistics()

            XCTAssertEqual(
                statistics.matchCache.entryCount,
                0
            )
        }

        XCTAssertEqual(
            coordinator.submittedRequestCount,
            20
        )
    }
}

extension IntelligentMatchingStressTests {

    @MainActor
    func testLargeBatchWithDuplicateProfiles() async throws {

        let actor = IntelligentMatchingActor(
            cacheCapacity: 200
        )

        let current = UserProfile(name: "Alex")

        let profiles = makeProfiles(count: 500)

        let input = profiles + profiles + [current]

        let results = try await actor.match(
            currentUser: current,
            nearbyUsers: input
        )

        XCTAssertEqual(input.count, 1_001)

        XCTAssertEqual(results.count, 500)

        XCTAssertEqual(
            Set(results.map(\.profileID)),
            Set(profiles.map(\.id))
        )

        XCTAssertFalse(
            results.contains {
                $0.profileID == current.id
            }
        )

        XCTAssertTrue(
            results.allSatisfy {
                (0...100).contains($0.score)
            }
        )

        XCTAssertEqual(
            results.map(\.score),
            results.map(\.score).sorted(by: >)
        )

        let statistics = await actor.statistics()

        XCTAssertEqual(
            statistics.matchCache.entryCount,
            200
        )

        XCTAssertEqual(
            statistics.matchCache.misses,
            500
        )

        XCTAssertEqual(
            statistics.matchCache.evictions,
            300
        )
    }
}

