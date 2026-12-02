//
//  IntelligentMatchingStatistics.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct IntelligentMatchingStatistics:
    Equatable,
    Sendable {

    let matchCache: HybridMatchCacheStatistics

    let embeddingCache: EmbeddingCacheStatistics

    let isSemanticMatchingAvailable: Bool
}
