//
//  IntelligentMatchingPerformanceTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import XCTest
import Foundation

@testable import CrossPath

final class IntelligentMatchingPerformanceTests: XCTestCase {

    // MARK: - Helpers

    @MainActor
    private func makeCurrentProfile() -> UserProfile {

        UserProfile(
            name: "Alex",
            profession: "Software Engineer",
            bio: """
                Experienced software engineer interested \
                in artificial intelligence and startups.
                """,
            interests: [
                "Swift",
                "Artificial Intelligence",
                "Startups",
                "Mobile Development",
                "Technology"
            ],
            intents: [
                .professional,
                .startup
            ]
        )
    }

    @MainActor
    private func makeProfiles(
        count: Int
    ) -> [UserProfile] {

        let professions = [
            "Software Engineer",
            "Startup Founder",
            "Product Designer",
            "Data Scientist",
            "Investor",
            "Researcher",
            "Product Manager",
            "Career Mentor"
        ]

        let interests = [
            "Machine Learning",
            "Swift",
            "Entrepreneurship",
            "Product Development",
            "Technology",
            "Research",
            "Networking",
            "Artificial Intelligence"
        ]

        return (0..<count).map { index in

            UserProfile(
                name: "User \(index)",
                profession: professions[
                    index % professions.count
                ],
                bio: """
                    Interested in technology, collaboration \
                    and professional development.
                    """,
                interests: [
                    interests[index % interests.count],
                    interests[(index + 1) % interests.count],
                    interests[(index + 2) % interests.count]
                ],
                intents: [
                    .professional,
                    .startup
                ]
            )
        }
    }

    @MainActor
    private func performanceOptions() -> XCTMeasureOptions {

        let options = XCTMeasureOptions()

        options.iterationCount = 5

        return options
    }
}

extension IntelligentMatchingPerformanceTests {

    @MainActor
    func testRuleBasedMatchingPerformance() {

        let service = MatchingService()

        let current = makeCurrentProfile()

        let profiles = makeProfiles(count: 100)

        measure(
            metrics: [
                XCTClockMetric(),
                XCTCPUMetric(),
                XCTMemoryMetric()
            ],
            options: performanceOptions()
        ) {

            for profile in profiles {

                _ = service.matchResult(
                    currentUser: current,
                    nearbyUser: profile
                )
            }
        }
    }
}

extension IntelligentMatchingPerformanceTests {

    @MainActor
    func testColdHybridMatchingPerformance() {

        let current = makeCurrentProfile()

        let profiles = makeProfiles(count: 20)

        measure(
            metrics: [
                XCTClockMetric(),
                XCTCPUMetric(),
                XCTMemoryMetric()
            ],
            options: performanceOptions()
        ) {

            let service = HybridMatchingService()

            for profile in profiles {

                _ = service.match(
                    currentUser: current,
                    nearbyUser: profile
                )
            }
        }
    }
}

extension IntelligentMatchingPerformanceTests {

    @MainActor
    func testWarmEmbeddingCachePerformance() {

        let service = HybridMatchingService()

        let current = makeCurrentProfile()

        let profiles = makeProfiles(count: 20)

        // Warm up embedding cache.

        for profile in profiles {

            _ = service.match(
                currentUser: current,
                nearbyUser: profile
            )
        }

        measure(
            metrics: [
                XCTClockMetric(),
                XCTCPUMetric(),
                XCTMemoryMetric()
            ],
            options: performanceOptions()
        ) {

            for profile in profiles {

                _ = service.match(
                    currentUser: current,
                    nearbyUser: profile
                )
            }
        }

        let statistics =
            service.embeddingCacheStatistics

        print(
            """
            Embedding Cache:
            Hits: \(statistics.hits)
            Misses: \(statistics.misses)
            Entries: \(statistics.entryCount)
            Hit Rate: \(statistics.hitRate * 100)%
            """
        )
    }
}

extension IntelligentMatchingPerformanceTests {

    @MainActor
    func testWarmHybridCachePerformance() {

        let service = HybridMatchCacheService(
            capacity: 200
        )

        let current = makeCurrentProfile()

        let profiles = makeProfiles(count: 20)

        // Populate hybrid cache.

        for profile in profiles {

            _ = service.match(
                currentUser: current,
                nearbyUser: profile
            )
        }

        measure(
            metrics: [
                XCTClockMetric(),
                XCTCPUMetric(),
                XCTMemoryMetric()
            ],
            options: performanceOptions()
        ) {

            for profile in profiles {

                _ = service.match(
                    currentUser: current,
                    nearbyUser: profile
                )
            }
        }

        let statistics = service.statistics

        XCTAssertEqual(
            statistics.misses,
            profiles.count
        )

        XCTAssertEqual(
            statistics.entryCount,
            profiles.count
        )

        print(
            """
            Hybrid Cache:
            Hits: \(statistics.hits)
            Misses: \(statistics.misses)
            Hit Rate: \(statistics.hitRate * 100)%
            """
        )
    }
}

extension IntelligentMatchingPerformanceTests {

    @MainActor
    func testActorScalability() async throws {

        let current = makeCurrentProfile()

        let clock = ContinuousClock()

        let profileCounts = [
            10,
            25,
            50,
            100,
            200,
            500
        ]

        print("===== CROSSPATH SCALABILITY =====")

        for count in profileCounts {

            let actor = IntelligentMatchingActor(
                cacheCapacity: 200
            )

            let profiles = makeProfiles(count: count)

            // Cold matching.

            let coldStart = clock.now

            let coldResults = try await actor.match(
                currentUser: current,
                nearbyUsers: profiles
            )

            let coldDuration =
                coldStart.duration(to: clock.now)

            XCTAssertEqual(
                coldResults.count,
                count
            )

            // Repeated matching.

            let warmStart = clock.now

            let warmResults = try await actor.match(
                currentUser: current,
                nearbyUsers: profiles
            )

            let warmDuration =
                warmStart.duration(to: clock.now)

            XCTAssertEqual(
                warmResults,
                coldResults
            )

            let statistics = await actor.statistics()

            print(
                """
                ----------------------------
                Profiles: \(count)
                Cold: \(milliseconds(coldDuration)) ms
                Repeated: \(milliseconds(warmDuration)) ms
                Hybrid Hits: \(statistics.matchCache.hits)
                Hybrid Misses: \(statistics.matchCache.misses)
                Hybrid Entries: \(statistics.matchCache.entryCount)
                Evictions: \(statistics.matchCache.evictions)
                ----------------------------
                """
            )

            await actor.releaseResources()
        }
    }

    private func milliseconds(
        _ duration: Duration
    ) -> Double {

        let components = duration.components

        return Double(components.seconds) * 1_000
            + Double(components.attoseconds)
            / 1_000_000_000_000_000
    }
}

extension IntelligentMatchingPerformanceTests {

    @MainActor
    func testResourceRecoveryPerformance() async throws {

        let actor = IntelligentMatchingActor()

        let current = makeCurrentProfile()

        let profiles = makeProfiles(count: 50)

        let clock = ContinuousClock()

        for iteration in 1...5 {

            let results = try await actor.match(
                currentUser: current,
                nearbyUsers: profiles
            )

            XCTAssertEqual(results.count, 50)

            let releaseStart = clock.now

            await actor.releaseResources()

            let releaseDuration =
                releaseStart.duration(to: clock.now)

            let recoveryStart = clock.now

            let recoveredResults = try await actor.match(
                currentUser: current,
                nearbyUsers: profiles
            )

            let recoveryDuration =
                recoveryStart.duration(to: clock.now)

            XCTAssertEqual(
                recoveredResults,
                results
            )

            print(
                """
                Recovery Cycle \(iteration)
                Release: \(milliseconds(releaseDuration)) ms
                Recovery: \(milliseconds(recoveryDuration)) ms
                """
            )
        }

        await actor.releaseResources()
    }
}

extension IntelligentMatchingPerformanceTests {

    @MainActor
    func testHybridCacheEfficiency() async throws {

        let actor = IntelligentMatchingActor(
            cacheCapacity: 200
        )

        let current = makeCurrentProfile()

        let profiles = makeProfiles(count: 100)

        for _ in 0..<10 {

            let results = try await actor.match(
                currentUser: current,
                nearbyUsers: profiles
            )

            XCTAssertEqual(
                results.count,
                100
            )
        }

        let statistics = await actor.statistics()

        XCTAssertEqual(
            statistics.matchCache.hits,
            900
        )

        XCTAssertEqual(
            statistics.matchCache.misses,
            100
        )

        XCTAssertEqual(
            statistics.matchCache.entryCount,
            100
        )

        XCTAssertEqual(
            statistics.matchCache.evictions,
            0
        )

        XCTAssertEqual(
            statistics.matchCache.hitRate,
            0.90,
            accuracy: 0.001
        )
    }
}
