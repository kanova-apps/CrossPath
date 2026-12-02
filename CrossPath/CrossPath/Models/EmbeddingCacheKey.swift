//
//  EmbeddingCacheKey.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct EmbeddingCacheKey:
    Hashable,
    Sendable {

    let text: String

    let modelType: EmbeddingModelType

    let language: String
}
