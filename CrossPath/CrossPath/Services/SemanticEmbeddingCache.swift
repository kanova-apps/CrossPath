//
//  SemanticEmbeddingCache.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct SemanticEmbeddingCache: Sendable {

    // MARK: - Cached Value

    private enum CachedValue: Sendable {

        case vector([Double])

        case unavailable

        var vector: [Double]? {

            switch self {

            case .vector(let vector):
                return vector

            case .unavailable:
                return nil
            }
        }
    }

    // MARK: - Cache Entry

    private struct Entry: Sendable {

        let value: CachedValue

        var lastAccess: UInt64
    }

    // MARK: - Properties

    private let capacity: Int

    private var entries: [EmbeddingCacheKey: Entry] = [:]

    private var accessCounter: UInt64 = 0

    private var hits = 0

    private var misses = 0

    private var evictions = 0

    // MARK: - Initialization

    init(capacity: Int = 512) {

        self.capacity = max(capacity, 1)
    }

    // MARK: - Lookup

    mutating func vector(
        for key: EmbeddingCacheKey,
        loader: () -> [Double]?
    ) -> [Double]? {

        accessCounter += 1

        if var entry = entries[key] {

            hits += 1

            entry.lastAccess = accessCounter

            entries[key] = entry

            return entry.value.vector
        }

        misses += 1

        let vector = loader()

        let value: CachedValue

        if let vector {

            value = .vector(vector)

        } else {

            value = .unavailable
        }

        if entries.count >= capacity {

            evictLeastRecentlyUsed()
        }

        entries[key] = Entry(
            value: value,
            lastAccess: accessCounter
        )

        return vector
    }

    // MARK: - Eviction

    private mutating func evictLeastRecentlyUsed() {

        guard let oldestKey = entries.min(
            by: {
                $0.value.lastAccess <
                    $1.value.lastAccess
            }
        )?.key else {
            return
        }

        entries.removeValue(forKey: oldestKey)

        evictions += 1
    }

    // MARK: - Statistics

    var statistics: EmbeddingCacheStatistics {

        EmbeddingCacheStatistics(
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

        accessCounter = 0

        hits = 0

        misses = 0

        evictions = 0
    }
}
