import Foundation
import XCTest
import Combine
import CoreBluetooth

@testable import CrossPath

final class DiscoveryViewModelTests: XCTestCase {

    @MainActor

    func testInitialState() {

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
        let context = DiscoveryViewModelTestContext()

        defer {

            context.cleanUp()

        }

        context.viewModel.handleApplicationDidEnterBackground()

        XCTAssertEqual(

            context.matchingCoordinator.clearCallCount,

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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

    func testBluetoothPoweredOffRespectsBuildPolicy() async {

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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
            0,
            "Bluetooth discovery must not start when Bluetooth is powered off."
        )
        XCTAssertFalse(
            context.viewModel.bluetoothDiscoveryEnabled
        )
    }

    @MainActor

    func testStopAndRestartDiscovery() async {

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

            context.matchingCoordinator.clearCallCount,

            1

        )

    }

    @MainActor

    func testForegroundRespectsBuildLifecyclePolicy() async {
        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
        let context = DiscoveryViewModelTestContext()
        defer { context.cleanUp() }

        await startDiscovery(context)
        let user = makeNearbyUser(profile: makeProfile(name: "Sarah"))
        context.bluetoothService.simulateNearbyUsers([user])
        await waitUntil { context.matchingCoordinator.matchCallCount == 1 }

        let originalSession = context.viewModel.discoverySession?.id
        XCTAssertNotNil(originalSession)
        context.viewModel.handleApplicationDidEnterBackground()
        await drainMainQueue()
        XCTAssertFalse(context.viewModel.isDiscovering)
        XCTAssertTrue(context.viewModel.nearbyUsers.isEmpty)
        XCTAssertFalse(context.matchingCoordinator.isMatching)

        if NetworkingBuildConfiguration.cloudNetworkingEnabled {
            XCTAssertTrue(context.viewModel.discoveryPaused)
            XCTAssertEqual(context.viewModel.discoverySession?.id, originalSession)
            context.viewModel.handleApplicationDidBecomeActive()
            await waitUntil { context.viewModel.isDiscovering }
            XCTAssertEqual(context.viewModel.discoverySession?.id, originalSession)
            XCTAssertFalse(context.viewModel.discoveryPaused)
        } else {
            XCTAssertNil(context.viewModel.discoverySession)
            context.viewModel.handleApplicationDidBecomeActive()
            await drainMainQueue()
            XCTAssertFalse(context.viewModel.isDiscovering)
            XCTAssertEqual(context.bluetoothService.startCallCount, 1)
            context.viewModel.startDiscovery()
            await waitUntil { context.viewModel.isDiscovering }
        }
        XCTAssertEqual(context.bluetoothService.startCallCount, 2)
        context.bluetoothService.simulateNearbyUsers([user])
        await waitUntil { context.matchingCoordinator.matchCallCount == 2 }
        XCTAssertTrue(context.viewModel.isIntelligentMatching)
    }

    @MainActor

    func testMemoryWarningRestoresRuleBasedScore() async throws {

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

        let previousAcceptance = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        defer {
            UserDefaults.standard.set(previousAcceptance, forKey: LegalAcceptanceStore.key)
        }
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

extension DiscoveryViewModelTests {
    @MainActor
    func testCannotStartDiscoveryWithoutLegalAcceptance() async {
        let defaults = UserDefaults.standard
        let previousAcceptance = defaults.object(forKey: LegalAcceptanceStore.key)
        defaults.removeObject(forKey: LegalAcceptanceStore.key)
        defer { defaults.set(previousAcceptance, forKey: LegalAcceptanceStore.key) }
        let context = DiscoveryViewModelTestContext()
        defer { context.cleanUp() }
        await waitUntil { context.viewModel.bluetoothState == .poweredOn }
        context.viewModel.profile = makeProfile()
        context.viewModel.startDiscovery()
        XCTAssertFalse(context.viewModel.isDiscovering)
        XCTAssertEqual(context.bluetoothService.startCallCount, 0)
        XCTAssertEqual(context.viewModel.errorMessage, "Please accept the Terms of Use before starting discovery.")
    }
}


extension DiscoveryViewModelTests {
    @MainActor
    func testGPSOnlyPauseResumeAndExplicitStop() async throws {
        guard NetworkingBuildConfiguration.cloudNetworkingEnabled else { throw XCTSkip("Cloud networking only") }
        let previous = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        let context = DiscoveryViewModelTestContext()
        defer {
            context.cleanUp()
            UserDefaults.standard.set(previous, forKey: LegalAcceptanceStore.key)
        }
        let vm = context.viewModel
        vm.setBluetoothDiscoveryEnabled(false)
        vm.wifiDiscoveryEnabled = false
        vm.gpsDiscoveryEnabled = true
        vm.profile = makeProfile()
        vm.startDiscovery()
        let session = try XCTUnwrap(vm.discoverySession)
        XCTAssertTrue(vm.isDiscovering)
        XCTAssertEqual(context.bluetoothService.startCallCount, 0)
        vm.handleApplicationDidEnterBackground()
        await drainMainQueue()
        XCTAssertTrue(vm.discoveryPaused)
        XCTAssertTrue(vm.gpsDiscoveryEnabled)
        XCTAssertFalse(vm.isDiscovering)
        vm.handleApplicationDidBecomeActive()
        await drainMainQueue()
        XCTAssertTrue(vm.isDiscovering)
        XCTAssertEqual(vm.discoverySession?.id, session.id)
        XCTAssertEqual(context.bluetoothService.startCallCount, 0)
        vm.handleApplicationDidEnterBackground()
        vm.stopDiscovery()
        vm.handleApplicationDidBecomeActive()
        await drainMainQueue()
        XCTAssertFalse(vm.isDiscovering)
        XCTAssertFalse(vm.discoveryPaused)
        XCTAssertNil(vm.discoverySession)
    }

    @MainActor
    func testNoProvidersDoesNotStartSession() async {
        let previous = UserDefaults.standard.object(forKey: LegalAcceptanceStore.key)
        LegalAcceptanceStore().acceptCurrentVersion()
        let context = DiscoveryViewModelTestContext()
        defer {
            context.cleanUp()
            UserDefaults.standard.set(previous, forKey: LegalAcceptanceStore.key)
        }
        let vm = context.viewModel
        vm.profile = makeProfile()
        vm.setBluetoothDiscoveryEnabled(false)
        vm.wifiDiscoveryEnabled = false
        vm.gpsDiscoveryEnabled = false
        vm.startDiscovery()
        await drainMainQueue()
        XCTAssertFalse(vm.isDiscovering)
        XCTAssertNil(vm.discoverySession)
        XCTAssertEqual(context.bluetoothService.startCallCount, 0)
        XCTAssertNotNil(vm.errorMessage)
    }
}
