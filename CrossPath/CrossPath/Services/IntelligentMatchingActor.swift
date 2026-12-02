//
//  IntelligentMatchingActor.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

actor IntelligentMatchingActor {

    // MARK: - Properties

    private let cacheCapacity: Int

    private var cacheService: HybridMatchCacheService?

    private let opportunityService =
        OpportunityDiscoveryService()

    // MARK: - Initialization

    init(cacheCapacity: Int = 200) {

        self.cacheCapacity = cacheCapacity
    }
    
    var isResourceInitialized: Bool {

        cacheService != nil
    }

    // MARK: - Lazy Initialization

    private func matchingCache()
        -> HybridMatchCacheService {

        if let cacheService {

            return cacheService
        }

        let service = HybridMatchCacheService(
            capacity: cacheCapacity
        )

        cacheService = service

        return service
    }

    // MARK: - Single Profile Matching

    func match(
        currentUser: UserProfile,
        nearbyUser: UserProfile
    ) throws -> IntelligentMatchResult {

        try Task.checkCancellation()

        let result = matchingCache().match(
            currentUser: currentUser,
            nearbyUser: nearbyUser
        )

        try Task.checkCancellation()

        let opportunities = opportunityService.discover(
            currentUser: currentUser,
            nearbyUser: nearbyUser,
            matchResult: result
        )

        try Task.checkCancellation()
        
        return IntelligentMatchResult(
            profileID: nearbyUser.id,
            currentSignature: ProfileMatchingSignature(
                profile: currentUser
            ),
            nearbySignature: ProfileMatchingSignature(
                profile: nearbyUser
            ),
            hybridResult: result,
            explanation: result.explanation,
            opportunities: opportunities
        )
    }

    // MARK: - Batch Matching

    func match(
        currentUser: UserProfile,
        nearbyUsers: [UserProfile]
    ) throws -> [IntelligentMatchResult] {

        try Task.checkCancellation()

        // Remove cached results for inactive profiles.
        let activeProfileIDs = Set(
            nearbyUsers
                .filter { $0.id != currentUser.id }
                .map(\.id)
        )

        cacheService?.retainProfiles(activeProfileIDs)

        var results: [IntelligentMatchResult] = []

        results.reserveCapacity(nearbyUsers.count)

        var processedIDs: Set<UUID> = []

        for nearbyUser in nearbyUsers {

            try Task.checkCancellation()

            guard nearbyUser.id != currentUser.id else {
                continue
            }

            guard processedIDs.insert(
                nearbyUser.id
            ).inserted else {
                continue
            }

            let result = try match(
                currentUser: currentUser,
                nearbyUser: nearbyUser
            )

            results.append(result)
        }

        try Task.checkCancellation()

        return results.sorted {

            if $0.score != $1.score {

                return $0.score > $1.score
            }

            return $0.profileID.uuidString <
                $1.profileID.uuidString
        }
    }

    // MARK: - Cache Invalidation

    func invalidate(profileID: UUID) {

        cacheService?.invalidate(
            profileID: profileID
        )
    }

    func retainProfiles(
        _ profileIDs: Set<UUID>
    ) {

        cacheService?.retainProfiles(profileIDs)
    }

    // MARK: - Statistics

    func statistics() -> IntelligentMatchingStatistics {

        guard let service = cacheService else {

            return IntelligentMatchingStatistics(

                matchCache: HybridMatchCacheStatistics(
                    hits: 0,
                    misses: 0,
                    evictions: 0,
                    entryCount: 0
                ),

                embeddingCache: EmbeddingCacheStatistics(
                    hits: 0,
                    misses: 0,
                    evictions: 0,
                    entryCount: 0
                ),

                isSemanticMatchingAvailable: false
            )
        }

        return IntelligentMatchingStatistics(
            matchCache: service.statistics,
            embeddingCache: service.embeddingStatistics,
            isSemanticMatchingAvailable:
                service.isSemanticMatchingAvailable
        )
    }

    // MARK: - Clear

    func clear() {

        cacheService?.clear()
    }

    // MARK: - Release Resources

    func releaseResources() {

        cacheService?.clear()

        cacheService = nil
    }
}
