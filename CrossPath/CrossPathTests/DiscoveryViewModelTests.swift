//
//  DiscoveryViewModelTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import XCTest
import Combine
import CoreBluetooth

@testable import CrossPath

final class DiscoveryViewModelTests: XCTestCase {

    @MainActor
    func testInitialState() {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        let viewModel = context.viewModel

        XCTAssertFalse(viewModel.isDiscovering)

        XCTAssertFalse(viewModel.isStartingDiscovery)

        XCTAssertFalse(viewModel.isIntelligentMatching)

        XCTAssertTrue(viewModel.nearbyUsers.isEmpty)

        XCTAssertTrue(viewModel.filteredUsers.isEmpty)

        XCTAssertTrue(viewModel.intelligentMatches.isEmpty)

        XCTAssertTrue(viewModel.nearbyOpportunities.isEmpty)

        XCTAssertTrue(viewModel.encounters.isEmpty)

        XCTAssertTrue(viewModel.favourites.isEmpty)
    }

    @MainActor
    func testStopDiscoveryCallsBluetoothService() {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        context.viewModel.stopDiscovery()

        XCTAssertEqual(
            context.bluetoothService.stopCallCount,
            1
        )

        XCTAssertFalse(
            context.viewModel.isDiscovering
        )
    }

    @MainActor
    func testStopDiscoveryClearsIntelligentMatching() {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        context.viewModel.stopDiscovery()

        XCTAssertEqual(
            context.matchingCoordinator.clearCallCount,
            1
        )

        XCTAssertFalse(
            context.viewModel.isIntelligentMatching
        )
    }

    @MainActor
    func testMemoryWarningReleasesMatchingResources() {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        context.viewModel.handleMemoryWarning()

        XCTAssertEqual(
            context.matchingCoordinator.releaseResourcesCallCount,
            1
        )

        XCTAssertTrue(
            context.viewModel.intelligentMatches.isEmpty
        )
    }

    @MainActor
    func testBackgroundCancelsIntelligentMatching() {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        context.viewModel.handleApplicationDidEnterBackground()

        XCTAssertEqual(
            context.matchingCoordinator.cancelCallCount,
            1
        )

        XCTAssertFalse(
            context.viewModel.isIntelligentMatching
        )
    }
}


extension DiscoveryViewModelTests {

    @MainActor
    private func makeProfile(
        name: String = "Alex",
        profession: String = "Software Engineer",
        interests: [String] = ["Swift", "AI"],
        intents: [ConnectionIntent] = [.professional, .startup]
    ) -> UserProfile {

        var profile = UserProfile()

        profile.name = name
        profile.profession = profession
        profile.interests = interests
        profile.intents = intents

        return profile
    }

    @MainActor
    private func makeNearbyUser(
        profile: UserProfile,
        rssi: Int = -50
    ) -> NearbyUser {

        NearbyUser(
            id: UUID(),
            profile: profile,
            rssi: rssi
        )
    }

    @MainActor
    private func drainMainQueue() async {

        await withCheckedContinuation {
            (continuation: CheckedContinuation<Void, Never>) in

            DispatchQueue.main.async {

                continuation.resume()
            }
        }
    }

    @MainActor
    private func waitUntil(
        timeout: TimeInterval = 2,
        file: StaticString = #filePath,
        line: UInt = #line,
        condition: @MainActor () -> Bool
    ) async {

        let clock = ContinuousClock()

        let deadline = clock.now.advanced(
            by: .seconds(timeout)
        )

        while !condition() {

            guard clock.now < deadline else {

                XCTFail(
                    "Condition was not satisfied before timeout.",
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

    @MainActor
    private func startDiscovery(
        _ context: DiscoveryViewModelTestContext
    ) async {

        await waitUntil {

            context.viewModel.bluetoothState == .poweredOn
        }

        context.viewModel.profile = makeProfile()

        context.viewModel.startDiscovery()

        await waitUntil {

            context.viewModel.isDiscovering
        }

        await drainMainQueue()
    }

    @MainActor
    private func makeIntelligentResult(
        context: DiscoveryViewModelTestContext,
        nearbyUser: NearbyUser
    ) async throws -> IntelligentMatchResult {

        let actor = IntelligentMatchingActor()

        return try await actor.match(
            currentUser: context.viewModel.profile,
            nearbyUser: nearbyUser.profile
        )
    }
}

extension DiscoveryViewModelTests {

    @MainActor
    func testStartDiscovery() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        XCTAssertTrue(context.viewModel.isDiscovering)

        XCTAssertFalse(
            context.viewModel.isStartingDiscovery
        )

        XCTAssertEqual(
            context.bluetoothService.startCallCount,
            1
        )

        XCTAssertNotNil(
            context.viewModel.discoverySession
        )
    }

    @MainActor
    func testCannotStartDiscoveryWithInvalidProfile() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await drainMainQueue()

        context.viewModel.profile = UserProfile()

        context.viewModel.startDiscovery()

        XCTAssertFalse(context.viewModel.isDiscovering)

        XCTAssertEqual(
            context.bluetoothService.startCallCount,
            0
        )
    }

    @MainActor
    func testCannotStartDiscoveryWhenBluetoothDisabled() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        context.bluetoothService.simulateBluetoothState(
            .poweredOff
        )

        await waitUntil {

            context.viewModel.bluetoothState == .poweredOff
        }

        context.viewModel.profile = makeProfile()

        context.viewModel.startDiscovery()

        XCTAssertFalse(context.viewModel.isDiscovering)

        XCTAssertEqual(
            context.bluetoothService.startCallCount,
            0
        )
    }

    @MainActor
    func testStopAndRestartDiscovery() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        context.viewModel.stopDiscovery()

        await drainMainQueue()

        XCTAssertFalse(context.viewModel.isDiscovering)

        XCTAssertNil(context.viewModel.discoverySession)

        context.viewModel.startDiscovery()

        await waitUntil {

            context.viewModel.isDiscovering
        }

        XCTAssertEqual(
            context.bluetoothService.startCallCount,
            2
        )
    }

    @MainActor
    func testBluetoothErrorStopsDiscovery() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        context.bluetoothService.simulateError(
            "Bluetooth connection failed."
        )

        await waitUntil {

            !context.viewModel.isDiscovering &&
            context.viewModel.errorMessage != nil
        }

        XCTAssertEqual(
            context.viewModel.errorMessage,
            "Bluetooth connection failed."
        )
    }
}

extension DiscoveryViewModelTests {

    @MainActor
    func testNearbyUserIsPublished() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        let user = makeNearbyUser(
            profile: makeProfile(name: "Sarah")
        )

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.viewModel.nearbyUsers.count == 1
        }

        XCTAssertEqual(
            context.viewModel.nearbyUsers.first?.profile.id,
            user.profile.id
        )

        XCTAssertEqual(
            context.viewModel.filteredUsers.count,
            1
        )
    }

    @MainActor
    func testDuplicateProfilesAreRemoved() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        let profile = makeProfile(name: "Sarah")

        let first = makeNearbyUser(
            profile: profile,
            rssi: -80
        )

        let second = makeNearbyUser(
            profile: profile,
            rssi: -45
        )

        context.bluetoothService.simulateNearbyUsers([
            first,
            second
        ])

        await waitUntil {

            context.viewModel.nearbyUsers.count == 1
        }

        XCTAssertEqual(
            context.viewModel.nearbyUsers.first?.rssi,
            -45
        )
    }

    @MainActor
    func testCurrentUserIsExcluded() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        let currentUser = makeNearbyUser(
            profile: context.viewModel.profile
        )

        let otherUser = makeNearbyUser(
            profile: makeProfile(name: "Sarah")
        )

        context.bluetoothService.simulateNearbyUsers([
            currentUser,
            otherUser
        ])

        await waitUntil {

            context.viewModel.nearbyUsers.count == 1
        }

        XCTAssertEqual(
            context.viewModel.nearbyUsers.first?.profile.id,
            otherUser.profile.id
        )
    }

    @MainActor
    func testNearbyUserRemoval() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        let user = makeNearbyUser(
            profile: makeProfile(name: "Sarah")
        )

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.viewModel.nearbyUsers.count == 1
        }

        context.bluetoothService.simulateNearbyUsers([])

        await waitUntil {

            context.viewModel.nearbyUsers.isEmpty
        }

        XCTAssertTrue(
            context.viewModel.filteredUsers.isEmpty
        )

        XCTAssertTrue(
            context.viewModel.nearbyOpportunities.isEmpty
        )
    }
}

extension DiscoveryViewModelTests {

    @MainActor
    func testNearbyUserTriggersIntelligentMatching() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        let user = makeNearbyUser(
            profile: makeProfile(name: "Sarah")
        )

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.matchingCoordinator.matchCallCount == 1
        }

        XCTAssertTrue(
            context.viewModel.isIntelligentMatching
        )

        XCTAssertEqual(
            context.matchingCoordinator.lastNearbyUsers.first?.id,
            user.profile.id
        )
    }

    @MainActor
    func testIntelligentMatchingCompletionUpdatesScore() async throws {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        let user = makeNearbyUser(
            profile: makeProfile(
                name: "Sarah",
                profession: "Startup Founder"
            )
        )

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.viewModel.isIntelligentMatching
        }

        let result = try await makeIntelligentResult(
            context: context,
            nearbyUser: user
        )

        context.matchingCoordinator.completeMatching(
            with: [result]
        )

        XCTAssertFalse(
            context.viewModel.isIntelligentMatching
        )

        XCTAssertEqual(
            context.viewModel.intelligentMatches[
                user.profile.id
            ]?.score,
            result.score
        )

        XCTAssertEqual(
            context.viewModel.nearbyUsers.first?.matchScore,
            result.score
        )
    }

    @MainActor
    func testMatchingCompletionPublishesOpportunities() async throws {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        let user = makeNearbyUser(
            profile: makeProfile(
                name: "Sarah",
                profession: "Startup Founder"
            )
        )

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.viewModel.isIntelligentMatching
        }

        let result = try await makeIntelligentResult(
            context: context,
            nearbyUser: user
        )

        context.matchingCoordinator.completeMatching(
            with: [result]
        )

        XCTAssertFalse(
            context.viewModel.nearbyOpportunities.isEmpty
        )

        XCTAssertTrue(
            context.viewModel.nearbyOpportunities.contains {
                $0.type == .startupCollaboration
            }
        )
    }

    @MainActor
    func testMatchingFailureClearsLoadingState() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        let user = makeNearbyUser(
            profile: makeProfile(name: "Sarah")
        )

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.viewModel.isIntelligentMatching
        }

        context.matchingCoordinator.simulateFailure()

        XCTAssertFalse(
            context.viewModel.isIntelligentMatching
        )

        XCTAssertTrue(
            context.viewModel.intelligentMatches.isEmpty
        )

        XCTAssertEqual(
            context.viewModel.nearbyUsers.count,
            1
        )
    }

    @MainActor
    func testMatchingFailureAllowsRetry() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        var user = makeNearbyUser(
            profile: makeProfile(name: "Sarah")
        )

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.viewModel.isIntelligentMatching
        }

        context.matchingCoordinator.simulateFailure()

        let previousCount =
            context.matchingCoordinator.matchCallCount

        user.rssi = -60

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.matchingCoordinator.matchCallCount >
                previousCount
        }

        XCTAssertTrue(
            context.viewModel.isIntelligentMatching
        )
    }
}


extension DiscoveryViewModelTests {

    @MainActor
    func testRSSIChangesDoNotRestartMatching() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        var user = makeNearbyUser(
            profile: makeProfile(name: "Sarah")
        )

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.matchingCoordinator.matchCallCount == 1
        }

        user.rssi = -65

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.viewModel.nearbyUsers.first?.rssi == -65
        }

        XCTAssertEqual(
            context.matchingCoordinator.matchCallCount,
            1
        )
    }

    @MainActor
    func testProfileNameChangeDoesNotRestartMatching() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        var user = makeNearbyUser(
            profile: makeProfile(name: "Sarah")
        )

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.matchingCoordinator.matchCallCount == 1
        }

        user.profile.name = "Sarah Mitchell"

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.viewModel.nearbyUsers.first?.profile.name ==
                "Sarah Mitchell"
        }

        XCTAssertEqual(
            context.matchingCoordinator.matchCallCount,
            1
        )
    }

    @MainActor
    func testInterestChangeRestartsMatching() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        var user = makeNearbyUser(
            profile: makeProfile(name: "Sarah")
        )

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.matchingCoordinator.matchCallCount == 1
        }

        user.profile.interests.append("Machine Learning")

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.matchingCoordinator.matchCallCount == 2
        }

        XCTAssertTrue(
            context.viewModel.isIntelligentMatching
        )
    }

    @MainActor
    func testLocalProfileChangeRestartsMatching() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        let user = makeNearbyUser(
            profile: makeProfile(name: "Sarah")
        )

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.matchingCoordinator.matchCallCount == 1
        }

        context.viewModel.profile.interests.append(
            "Machine Learning"
        )

        await waitUntil {

            context.matchingCoordinator.matchCallCount == 2
        }

        XCTAssertEqual(
            context.matchingCoordinator.lastCurrentUser?.interests,
            context.viewModel.profile.interests
        )
    }
}

extension DiscoveryViewModelTests {

    @MainActor
    func testBlockingRemovesNearbyUser() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        let user = makeNearbyUser(
            profile: makeProfile(name: "Sarah")
        )

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.viewModel.nearbyUsers.count == 1
        }

        XCTAssertTrue(
            context.viewModel.blockProfile(user.profile)
        )

        XCTAssertTrue(
            context.viewModel.isBlocked(user.profile.id)
        )

        XCTAssertTrue(
            context.viewModel.nearbyUsers.isEmpty
        )

        XCTAssertTrue(
            context.viewModel.filteredUsers.isEmpty
        )

        XCTAssertTrue(
            context.matchingCoordinator.invalidatedProfileIDs
                .contains(user.profile.id)
        )
    }

    @MainActor
    func testBlockedProfileCannotReappear() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        var user = makeNearbyUser(
            profile: makeProfile(name: "Sarah")
        )

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.viewModel.nearbyUsers.count == 1
        }

        XCTAssertTrue(
            context.viewModel.blockProfile(user.profile)
        )

        user.rssi = -40

        context.bluetoothService.simulateNearbyUsers([user])

        await drainMainQueue()

        XCTAssertTrue(
            context.viewModel.nearbyUsers.isEmpty
        )
    }

    @MainActor
    func testStaleProfileSignatureIsRejected() async throws {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        var user = makeNearbyUser(
            profile: makeProfile(name: "Sarah")
        )

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.viewModel.isIntelligentMatching
        }

        let staleResult = try await makeIntelligentResult(
            context: context,
            nearbyUser: user
        )

        user.profile.profession = "Photographer"

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.matchingCoordinator.matchCallCount == 2
        }

        context.matchingCoordinator.completeMatching(
            with: [staleResult]
        )

        XCTAssertNil(
            context.viewModel.intelligentMatches[
                user.profile.id
            ]
        )

        XCTAssertTrue(
            context.viewModel.nearbyOpportunities.isEmpty
        )
    }

    @MainActor
    func testCannotBlockCurrentUser() {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        let result = context.viewModel.blockProfile(
            context.viewModel.profile
        )

        XCTAssertFalse(result)

        XCTAssertTrue(
            context.viewModel.blockedProfiles.isEmpty
        )
    }
}

extension DiscoveryViewModelTests {

    @MainActor
    func testDiscoveryFilterUpdatesVisibleUsers() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        let first = makeNearbyUser(
            profile: makeProfile(
                name: "Sarah",
                intents: [.professional]
            )
        )

        let second = makeNearbyUser(
            profile: makeProfile(
                name: "James",
                intents: [.travel]
            )
        )

        context.bluetoothService.simulateNearbyUsers([
            first,
            second
        ])

        await waitUntil {

            context.viewModel.nearbyUsers.count == 2
        }

        var filter = DiscoveryFilter()

        filter.intent = .professional

        context.viewModel.applyFilter(filter)

        XCTAssertEqual(
            context.viewModel.filteredUsers.count,
            1
        )

        XCTAssertEqual(
            context.viewModel.filteredUsers.first?.profile.id,
            first.profile.id
        )
    }

    @MainActor
    func testResetFiltersRestoresNearbyUsers() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        let user = makeNearbyUser(
            profile: makeProfile(
                name: "Sarah",
                intents: [.professional]
            )
        )

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.viewModel.nearbyUsers.count == 1
        }

        var filter = DiscoveryFilter()

        filter.intent = .travel

        context.viewModel.applyFilter(filter)

        XCTAssertTrue(
            context.viewModel.filteredUsers.isEmpty
        )

        context.viewModel.resetFilters()

        XCTAssertEqual(
            context.viewModel.filteredUsers.count,
            1
        )
    }
}

extension DiscoveryViewModelTests {

    @MainActor
    func testBackgroundCancelsActiveMatching() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        let user = makeNearbyUser(
            profile: makeProfile(name: "Sarah")
        )

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.viewModel.isIntelligentMatching
        }

        context.viewModel.handleApplicationDidEnterBackground()

        XCTAssertFalse(
            context.viewModel.isIntelligentMatching
        )

        XCTAssertFalse(
            context.matchingCoordinator.isMatching
        )

        XCTAssertEqual(
            context.matchingCoordinator.cancelCallCount,
            1
        )
    }

    @MainActor
    func testForegroundRestartsMatching() async {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        let user = makeNearbyUser(
            profile: makeProfile(name: "Sarah")
        )

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.matchingCoordinator.matchCallCount == 1
        }

        context.viewModel.handleApplicationDidEnterBackground()

        context.viewModel.handleApplicationDidBecomeActive()

        await waitUntil {

            context.matchingCoordinator.matchCallCount == 2
        }

        XCTAssertTrue(
            context.viewModel.isIntelligentMatching
        )
    }

    @MainActor
    func testMemoryWarningRestoresRuleBasedScore() async throws {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        let user = makeNearbyUser(
            profile: makeProfile(
                name: "Sarah",
                profession: "Startup Founder"
            )
        )

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.viewModel.isIntelligentMatching
        }

        let baselineScore = context.viewModel.matchResult(
            for: user
        ).score

        let result = try await makeIntelligentResult(
            context: context,
            nearbyUser: user
        )

        context.matchingCoordinator.completeMatching(
            with: [result]
        )

        context.viewModel.handleMemoryWarning()

        XCTAssertTrue(
            context.viewModel.intelligentMatches.isEmpty
        )

        XCTAssertTrue(
            context.viewModel.nearbyOpportunities.isEmpty
        )

        XCTAssertEqual(
            context.viewModel.nearbyUsers.first?.matchScore,
            baselineScore
        )

        XCTAssertEqual(
            context.matchingCoordinator.releaseResourcesCallCount,
            1
        )
    }

    @MainActor
    func testStopDiscoveryClearsLiveResults() async throws {

        let context = DiscoveryViewModelTestContext()

        defer {
            context.cleanUp()
        }

        await startDiscovery(context)

        let user = makeNearbyUser(
            profile: makeProfile(
                name: "Sarah",
                profession: "Startup Founder"
            )
        )

        context.bluetoothService.simulateNearbyUsers([user])

        await waitUntil {

            context.viewModel.isIntelligentMatching
        }

        let result = try await makeIntelligentResult(
            context: context,
            nearbyUser: user
        )

        context.matchingCoordinator.completeMatching(
            with: [result]
        )

        context.viewModel.stopDiscovery()

        XCTAssertFalse(
            context.viewModel.isDiscovering
        )

        XCTAssertFalse(
            context.viewModel.isIntelligentMatching
        )

        XCTAssertTrue(
            context.viewModel.nearbyUsers.isEmpty
        )

        XCTAssertTrue(
            context.viewModel.filteredUsers.isEmpty
        )

        XCTAssertTrue(
            context.viewModel.intelligentMatches.isEmpty
        )

        XCTAssertTrue(
            context.viewModel.nearbyOpportunities.isEmpty
        )

        XCTAssertNil(
            context.viewModel.discoverySession
        )
    }
}
