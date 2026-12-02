//
//  MatchCacheService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

@MainActor
final class MatchCacheService {

    // MARK: - Cache Entry

    private struct CacheEntry {

        let profile: UserProfile

        let result: MatchResult
    }

    // MARK: - Properties

    private let matchingService: MatchingService

    private var currentProfile: UserProfile?

    private var cache: [UUID: CacheEntry] = [:]

    // MARK: - Initialization

    init(
        matchingService: MatchingService = .init()
    ) {

        self.matchingService = matchingService
    }

    // MARK: - Matching

    func match(
        currentUser: UserProfile,
        nearbyUser: UserProfile
    ) -> MatchResult {

        if currentProfile != currentUser {

            cache.removeAll()

            currentProfile = currentUser
        }

        if let entry = cache[nearbyUser.id],
           entry.profile == nearbyUser {

            return entry.result
        }

        let result = matchingService.matchResult(
            currentUser: currentUser,
            nearbyUser: nearbyUser
        )

        cache[nearbyUser.id] = CacheEntry(
            profile: nearbyUser,
            result: result
        )

        return result
    }

    // MARK: - Cache Management

    func retainProfiles(
        _ profileIDs: Set<UUID>
    ) {

        cache = cache.filter {
            profileIDs.contains($0.key)
        }
    }

    func invalidate(
        profileID: UUID
    ) {

        cache.removeValue(
            forKey: profileID
        )
    }

    func clear() {

        cache.removeAll()

        currentProfile = nil
    }

    // MARK: - Statistics

    var count: Int {

        cache.count
    }
}
