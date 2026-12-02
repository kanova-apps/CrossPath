//
//  IntelligentMatchingCoordinatorTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import XCTest
@testable import CrossPath

final class IntelligentMatchingCoordinatorTests:
    XCTestCase {

    @MainActor
    func testMatchingCompletion() async {

        let coordinator =
            IntelligentMatchingCoordinator()

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        let completed = expectation(
            description: "Matching completed"
        )

        coordinator.match(
            currentUser: current,
            nearbyUsers: [nearby]
        ) { results in

            XCTAssertEqual(results.count, 1)

            XCTAssertEqual(
                results.first?.profileID,
                nearby.id
            )

            completed.fulfill()
        }

        await fulfillment(
            of: [completed],
            timeout: 15
        )
    }

    @MainActor
    func testOnlyLatestRequestCompletes() async {

        let coordinator =
            IntelligentMatchingCoordinator()

        let current = UserProfile(name: "Alex")

        let first = UserProfile(name: "Sarah")

        let second = UserProfile(name: "James")

        let completed = expectation(
            description: "Latest request completed"
        )

        coordinator.match(
            currentUser: current,
            nearbyUsers: [first]
        ) { _ in

            XCTFail("Outdated request completed")
        }

        coordinator.match(
            currentUser: current,
            nearbyUsers: [second]
        ) { results in

            XCTAssertEqual(
                results.first?.profileID,
                second.id
            )

            completed.fulfill()
        }

        await fulfillment(
            of: [completed],
            timeout: 15
        )
    }

    @MainActor
    func testCancellationSuppressesCompletion() async {

        let coordinator =
            IntelligentMatchingCoordinator()

        let completed = expectation(
            description: "Cancelled request completed"
        )

        completed.isInverted = true

        coordinator.match(
            currentUser: UserProfile(name: "Alex"),
            nearbyUsers: [
                UserProfile(name: "Sarah")
            ]
        ) { _ in

            completed.fulfill()
        }

        coordinator.cancel()

        await fulfillment(
            of: [completed],
            timeout: 0.5
        )
    }

    @MainActor
    func testClearBeforeNewRequest() async {

        let coordinator =
            IntelligentMatchingCoordinator()

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        let first = expectation(
            description: "First matching completed"
        )

        coordinator.match(
            currentUser: current,
            nearbyUsers: [nearby]
        ) { _ in

            first.fulfill()
        }

        await fulfillment(
            of: [first],
            timeout: 15
        )

        coordinator.clear()

        let second = expectation(
            description: "Second matching completed"
        )

        coordinator.match(
            currentUser: current,
            nearbyUsers: [nearby]
        ) { _ in

            second.fulfill()
        }

        await fulfillment(
            of: [second],
            timeout: 15
        )

        let statistics = await coordinator.statistics()

        XCTAssertEqual(
            statistics.matchCache.misses,
            1
        )

        XCTAssertEqual(
            statistics.matchCache.hits,
            0
        )
    }
    
    @MainActor
    func testIdenticalActiveRequestsAreDeduplicated() async {

        let coordinator = IntelligentMatchingCoordinator()

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        let completed = expectation(
            description: "Latest completion"
        )

        coordinator.match(
            currentUser: current,
            nearbyUsers: [nearby]
        ) { _ in

            XCTFail("Old completion should be replaced")
        }

        coordinator.match(
            currentUser: current,
            nearbyUsers: [nearby]
        ) { results in

            XCTAssertEqual(results.count, 1)

            completed.fulfill()
        }

        XCTAssertEqual(
            coordinator.submittedRequestCount,
            1
        )

        XCTAssertEqual(
            coordinator.deduplicatedRequestCount,
            1
        )

        await fulfillment(
            of: [completed],
            timeout: 15
        )
    }
    
    @MainActor
    func testCompletedResultsAreReused() async {

        let coordinator = IntelligentMatchingCoordinator()

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        let completed = expectation(
            description: "Initial matching"
        )

        coordinator.match(
            currentUser: current,
            nearbyUsers: [nearby]
        ) { _ in

            completed.fulfill()
        }

        await fulfillment(
            of: [completed],
            timeout: 15
        )

        var receivedResults = false

        coordinator.match(
            currentUser: current,
            nearbyUsers: [nearby]
        ) { results in

            receivedResults = true

            XCTAssertEqual(results.count, 1)
        }

        XCTAssertTrue(receivedResults)

        XCTAssertEqual(
            coordinator.submittedRequestCount,
            1
        )

        XCTAssertEqual(
            coordinator.reusedResultCount,
            1
        )
    }
    
    @MainActor
    func testRepeatedUpdatesDoNotRestartMatching() async {

        let coordinator = IntelligentMatchingCoordinator()

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        let completed = expectation(
            description: "Matching completed"
        )

        for index in 0..<100 {

            coordinator.match(
                currentUser: current,
                nearbyUsers: [nearby]
            ) { _ in

                if index == 99 {

                    completed.fulfill()

                } else {

                    XCTFail("Unexpected completion")
                }
            }
        }

        XCTAssertEqual(
            coordinator.submittedRequestCount,
            1
        )

        XCTAssertEqual(
            coordinator.deduplicatedRequestCount,
            99
        )

        await fulfillment(
            of: [completed],
            timeout: 15
        )
    }
    
    @MainActor
    func testCachedOpportunityUsesUpdatedProfile() async {

        let coordinator = IntelligentMatchingCoordinator()

        let current = UserProfile(
            name: "Alex",
            profession: "Engineer",
            intents: [.startup]
        )

        var nearby = UserProfile(
            name: "Sarah",
            profession: "Founder",
            intents: [.startup]
        )

        let completed = expectation(
            description: "Initial matching"
        )

        coordinator.match(
            currentUser: current,
            nearbyUsers: [nearby]
        ) { results in

            XCTAssertTrue(
                results.first?.hasOpportunity == true
            )

            completed.fulfill()
        }

        await fulfillment(
            of: [completed],
            timeout: 15
        )

        nearby.name = "Sarah Mitchell"

        coordinator.match(
            currentUser: current,
            nearbyUsers: [nearby]
        ) { results in

            XCTAssertEqual(
                results.first?.opportunities.first?.profile.name,
                "Sarah Mitchell"
            )
        }

        XCTAssertEqual(
            coordinator.submittedRequestCount,
            1
        )

        XCTAssertEqual(
            coordinator.reusedResultCount,
            1
        )
    }
    
    @MainActor
    func testClearResetsRequestStatistics() {

        let coordinator = IntelligentMatchingCoordinator()

        let current = UserProfile(name: "Alex")

        let nearby = UserProfile(name: "Sarah")

        coordinator.match(
            currentUser: current,
            nearbyUsers: [nearby]
        ) { _ in

            XCTFail("Cancelled request completed")
        }

        coordinator.clear()

        XCTAssertFalse(coordinator.isMatching)

        XCTAssertEqual(
            coordinator.submittedRequestCount,
            0
        )

        XCTAssertEqual(
            coordinator.deduplicatedRequestCount,
            0
        )

        XCTAssertEqual(
            coordinator.reusedResultCount,
            0
        )
    }
}
