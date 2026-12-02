//
//  HybridMatchCache.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct HybridMatchCache: Sendable {

    // MARK: - Cache Entry

    private struct Entry: Sendable {

        let signature: ProfileMatchingSignature

        let result: HybridMatchResult

        var lastAccess: UInt64
    }

    // MARK: - Properties

    private let capacity: Int

    private var currentSignature:
        ProfileMatchingSignature?

    private var entries: [UUID: Entry] = [:]

    private var accessCounter: UInt64 = 0

    private var hits = 0

    private var misses = 0

    private var evictions = 0

    // MARK: - Initialization

    init(capacity: Int = 200) {

        self.capacity = max(capacity, 1)
    }

    // MARK: - Match

    mutating func match(
        currentUser: UserProfile,
        nearbyUser: UserProfile,
        loader: () -> HybridMatchResult
    ) -> HybridMatchResult {

        let currentSignature =
            ProfileMatchingSignature(
                profile: currentUser
            )

        let nearbySignature =
            ProfileMatchingSignature(
                profile: nearbyUser
            )

        // Invalidate results when the current
        // user's matching attributes change.

        if self.currentSignature != currentSignature {

            entries.removeAll()

            self.currentSignature = currentSignature
        }

        accessCounter += 1

        let profileID = nearbyUser.id

        // MARK: - Cache Hit

        if var entry = entries[profileID],

           entry.signature == nearbySignature {

            hits += 1

            entry.lastAccess = accessCounter

            entries[profileID] = entry

            return entry.result
        }

        // MARK: - Cache Miss

        misses += 1

        let result = loader()

        if entries[profileID] == nil,

           entries.count >= capacity {

            evictLeastRecentlyUsed()
        }

        entries[profileID] = Entry(
            signature: nearbySignature,
            result: result,
            lastAccess: accessCounter
        )

        return result
    }

    // MARK: - Eviction

    private mutating func evictLeastRecentlyUsed() {

        guard let oldestID = entries.min(
            by: {
                $0.value.lastAccess <
                    $1.value.lastAccess
            }
        )?.key else {
            return
        }

        entries.removeValue(forKey: oldestID)

        evictions += 1
    }

    // MARK: - Invalidation

    mutating func invalidate(
        profileID: UUID
    ) {

        entries.removeValue(
            forKey: profileID
        )
    }

    mutating func retainProfiles(
        _ profileIDs: Set<UUID>
    ) {

        entries = entries.filter {

            profileIDs.contains($0.key)
        }
    }

    // MARK: - Statistics

    var statistics: HybridMatchCacheStatistics {

        HybridMatchCacheStatistics(
            hits: hits,
            misses: misses,
            evictions: evictions,
            entryCount: entries.count
        )
    }

    var count: Int {

        entries.count
    }

    // MARK: - Clear

    mutating func clear() {

        entries.removeAll()

        currentSignature = nil

        accessCounter = 0

        hits = 0

        misses = 0

        evictions = 0
    }
}
