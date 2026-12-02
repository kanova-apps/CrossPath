//
//  MockIntelligentMatchingCoordinator.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

@testable import CrossPath

@MainActor
final class MockIntelligentMatchingCoordinator:
    IntelligentMatchingCoordinatorProtocol {

    // MARK: - State

    private(set) var isMatching = false

    private(set) var matchCallCount = 0

    private(set) var cancelCallCount = 0

    private(set) var clearCallCount = 0

    private(set) var releaseResourcesCallCount = 0

    private(set) var invalidatedProfileIDs: [UUID] = []

    private(set) var retainedProfileIDs: Set<UUID> = []

    private(set) var lastCurrentUser: UserProfile?

    private(set) var lastNearbyUsers: [UserProfile] = []

    private var pendingCompletion:
        (@MainActor ([IntelligentMatchResult]) -> Void)?

    // MARK: - Matching

    func match(
        currentUser: UserProfile,
        nearbyUsers: [UserProfile],
        completion: @escaping @MainActor (
            [IntelligentMatchResult]
        ) -> Void
    ) {

        matchCallCount += 1

        lastCurrentUser = currentUser

        lastNearbyUsers = nearbyUsers

        pendingCompletion = completion

        isMatching = true
    }

    // MARK: - Simulation

    func completeMatching(
        with results: [IntelligentMatchResult]
    ) {

        let completion = pendingCompletion

        pendingCompletion = nil

        isMatching = false

        completion?(results)
    }

    func simulateFailure() {

        completeMatching(with: [])
    }

    // MARK: - Cancellation

    func cancel() {

        cancelCallCount += 1

        pendingCompletion = nil

        isMatching = false
    }

    // MARK: - Cache Maintenance

    func invalidate(profileID: UUID) {

        invalidatedProfileIDs.append(profileID)

        pendingCompletion = nil

        isMatching = false
    }

    func retainProfiles(
        _ profileIDs: Set<UUID>
    ) {

        retainedProfileIDs = profileIDs

        pendingCompletion = nil

        isMatching = false
    }

    func clear() {

        clearCallCount += 1

        pendingCompletion = nil

        isMatching = false

        lastCurrentUser = nil

        lastNearbyUsers.removeAll()
    }

    func releaseResources() {

        releaseResourcesCallCount += 1

        pendingCompletion = nil

        isMatching = false

        lastCurrentUser = nil

        lastNearbyUsers.removeAll()
    }

    // MARK: - Reset

    func reset() {

        pendingCompletion = nil

        isMatching = false

        matchCallCount = 0

        cancelCallCount = 0

        clearCallCount = 0

        releaseResourcesCallCount = 0

        invalidatedProfileIDs.removeAll()

        retainedProfileIDs.removeAll()

        lastCurrentUser = nil

        lastNearbyUsers.removeAll()
    }
}
