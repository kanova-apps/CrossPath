//
//  IntelligentMatchingCoordinator.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

@MainActor
final class IntelligentMatchingCoordinator {

    // MARK: - Properties

    private let matchingActor: IntelligentMatchingActor

    private var matchingTask: Task<Void, Never>?

    private var maintenanceTask: Task<Void, Never>?

    private var requestID = UUID()

    private var activeSignature: MatchingRequestSignature?

    private var completedSignature: MatchingRequestSignature?

    private var completedResults: [IntelligentMatchResult] = []

    private var latestProfiles: [UUID: UserProfile] = [:]

    private var latestCompletion:
        (@MainActor ([IntelligentMatchResult]) -> Void)?

    // MARK: - Statistics

    private(set) var submittedRequestCount = 0

    private(set) var deduplicatedRequestCount = 0

    private(set) var reusedResultCount = 0

    var isMatching: Bool {

        matchingTask != nil
    }

    // MARK: - Initialization

    init(
        matchingActor: IntelligentMatchingActor = .init()
    ) {

        self.matchingActor = matchingActor
    }

    // MARK: - Match

    func match(
        currentUser: UserProfile,
        nearbyUsers: [UserProfile],
        completion: @escaping @MainActor
            ([IntelligentMatchResult]) -> Void
    ) {

        let profiles = uniqueProfiles(
            nearbyUsers,
            excluding: currentUser.id
        )

        let signature = MatchingRequestSignature(
            currentUser: currentUser,
            nearbyUsers: profiles
        )

        latestProfiles = Dictionary(
            uniqueKeysWithValues: profiles.map {
                ($0.id, $0)
            }
        )

        latestCompletion = completion

        // MARK: - Existing Request

        if activeSignature == signature,

           matchingTask != nil {

            deduplicatedRequestCount += 1

            return
        }

        // MARK: - Completed Request

        if completedSignature == signature {

            cancelActiveRequest()

            reusedResultCount += 1

            let results = refreshPresentation(
                completedResults
            )

            completedResults = results

            latestCompletion = nil

            completion(results)

            return
        }

        // MARK: - New Request

        cancelActiveRequest()

        completedSignature = nil

        completedResults.removeAll()

        activeSignature = signature

        submittedRequestCount += 1

        let currentRequestID = requestID

        let actor = matchingActor

        let pendingMaintenance = maintenanceTask

        matchingTask = Task { [weak self] in

            await pendingMaintenance?.value

            guard !Task.isCancelled else {
                return
            }

            do {

                let results = try await actor.match(
                    currentUser: currentUser,
                    nearbyUsers: profiles
                )

                guard !Task.isCancelled,

                      let self,

                      self.requestID == currentRequestID else {

                    return
                }

                self.finishMatching(
                    results,
                    signature: signature
                )

            } catch {

                guard let self,
                      self.requestID == currentRequestID else {

                    return
                }

                self.matchingTask = nil

                self.activeSignature = nil

                let completion = self.latestCompletion

                self.latestCompletion = nil

                completion?([])
            }
        }
    }

    // MARK: - Finish Matching

    private func finishMatching(
        _ results: [IntelligentMatchResult],
        signature: MatchingRequestSignature
    ) {

        let refreshedResults = refreshPresentation(
            results
        )

        completedSignature = signature

        completedResults = refreshedResults

        activeSignature = nil

        matchingTask = nil

        let completion = latestCompletion

        latestCompletion = nil

        completion?(refreshedResults)
    }

    // MARK: - Presentation Refresh

    private func refreshPresentation(
        _ results: [IntelligentMatchResult]
    ) -> [IntelligentMatchResult] {

        results.compactMap { result in

            guard let profile =
                latestProfiles[result.profileID],

                ProfileMatchingSignature(profile: profile)
                    == result.nearbySignature else {

                return nil
            }

            return result.updatingProfile(profile)
        }
    }

    // MARK: - Unique Profiles

    private func uniqueProfiles(
        _ profiles: [UserProfile],
        excluding currentProfileID: UUID
    ) -> [UserProfile] {

        var seenIDs: Set<UUID> = []

        return profiles.filter {

            $0.id != currentProfileID &&
            seenIDs.insert($0.id).inserted
        }
    }

    // MARK: - Cancellation

    private func cancelActiveRequest() {

        requestID = UUID()

        matchingTask?.cancel()

        matchingTask = nil

        activeSignature = nil
    }

    func cancel() {

        cancelActiveRequest()

        latestCompletion = nil
    }

    // MARK: - Reset Request State

    private func resetRequestState() {

        cancel()

        completedSignature = nil

        completedResults.removeAll()

        latestProfiles.removeAll()
    }

    // MARK: - Cache Invalidation

    func invalidate(profileID: UUID) {

        resetRequestState()

        enqueueMaintenance { actor in

            await actor.invalidate(
                profileID: profileID
            )
        }
    }

    func retainProfiles(
        _ profileIDs: Set<UUID>
    ) {

        resetRequestState()

        enqueueMaintenance { actor in

            await actor.retainProfiles(profileIDs)
        }
    }

    // MARK: - Clear

    func clear() {

        resetRequestState()

        resetRequestStatistics()

        enqueueMaintenance { actor in

            await actor.clear()
        }
    }

    // MARK: - Release Resources

    func releaseResources() {

        resetRequestState()

        resetRequestStatistics()

        enqueueMaintenance { actor in

            await actor.releaseResources()
        }
    }

    // MARK: - Ordered Maintenance

    private func enqueueMaintenance(
        _ operation: @escaping @Sendable
            (IntelligentMatchingActor) async -> Void
    ) {

        let previous = maintenanceTask

        let actor = matchingActor

        maintenanceTask = Task {

            await previous?.value

            await operation(actor)
        }
    }

    // MARK: - Statistics

    func statistics() async
        -> IntelligentMatchingStatistics {

        await maintenanceTask?.value

        return await matchingActor.statistics()
    }

    private func resetRequestStatistics() {

        submittedRequestCount = 0

        deduplicatedRequestCount = 0

        reusedResultCount = 0
    }
}



// MARK: - IntelligentMatchingCoordinatorProtocol

extension IntelligentMatchingCoordinator: IntelligentMatchingCoordinatorProtocol {}
