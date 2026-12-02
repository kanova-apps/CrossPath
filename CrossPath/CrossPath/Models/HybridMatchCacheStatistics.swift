//
//  HybridMatchCacheStatistics.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct HybridMatchCacheStatistics:
    Equatable,
    Sendable {

    let hits: Int

    let misses: Int

    let evictions: Int

    let entryCount: Int

    var totalRequests: Int {

        hits + misses
    }

    var hitRate: Double {

        guard totalRequests > 0 else {
            return 0
        }

        return Double(hits) /
            Double(totalRequests)
    }
}
