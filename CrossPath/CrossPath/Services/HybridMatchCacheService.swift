//
//  HybridMatchCacheService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated final class HybridMatchCacheService {

    // MARK: - Properties

    private let matchingService: HybridMatchingService

    private var cache: HybridMatchCache

    // MARK: - Initialization

    init(
        matchingService: HybridMatchingService? = nil,
        capacity: Int = 200
    ) {

        self.matchingService =
            matchingService ?? HybridMatchingService()

        self.cache = HybridMatchCache(
            capacity: capacity
        )
    }

    // MARK: - Match

    func match(
        currentUser: UserProfile,
        nearbyUser: UserProfile
    ) -> HybridMatchResult {

        let service = matchingService

        return cache.match(
            currentUser: currentUser,
            nearbyUser: nearbyUser
        ) {

            service.match(
                currentUser: currentUser,
                nearbyUser: nearbyUser
            )
        }
    }

    // MARK: - Invalidation

    func invalidate(
        profileID: UUID
    ) {

        cache.invalidate(
            profileID: profileID
        )
    }

    func retainProfiles(
        _ profileIDs: Set<UUID>
    ) {

        cache.retainProfiles(profileIDs)
    }

    // MARK: - Statistics

    var statistics: HybridMatchCacheStatistics {

        cache.statistics
    }

    var embeddingStatistics: EmbeddingCacheStatistics {

        matchingService.embeddingCacheStatistics
    }

    var count: Int {

        cache.count
    }

    var isSemanticMatchingAvailable: Bool {

        matchingService.isSemanticMatchingAvailable
    }

    // MARK: - Clear

    func clear() {

        cache.clear()

        matchingService.clearEmbeddingCache()
    }
}
