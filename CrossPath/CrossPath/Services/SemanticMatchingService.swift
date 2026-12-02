//
//  SemanticMatchingService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation
import NaturalLanguage

nonisolated final class SemanticMatchingService {

    // MARK: - Properties

    private let language: NLLanguage

    private let sentenceEmbedding: NLEmbedding?

    private let wordEmbedding: NLEmbedding?

    private var cache: SemanticEmbeddingCache

    // MARK: - Initialization

    init(
        language: NLLanguage = .english,
        cacheCapacity: Int = 512
    ) {

        self.language = language

        self.sentenceEmbedding =
            NLEmbedding.sentenceEmbedding(
                for: language
            )

        self.wordEmbedding =
            NLEmbedding.wordEmbedding(
                for: language
            )

        self.cache = SemanticEmbeddingCache(
            capacity: cacheCapacity
        )
    }

    // MARK: - Availability

    var isAvailable: Bool {

        sentenceEmbedding != nil ||
        wordEmbedding != nil
    }

    // MARK: - Similarity

    func similarity(
        between first: String,
        and second: String
    ) -> Double {

        let firstText = normalize(first)

        let secondText = normalize(second)

        guard !firstText.isEmpty,
              !secondText.isEmpty else {
            return 0
        }

        if firstText == secondText {

            return 1
        }

        // MARK: - Sentence Embeddings

        if let embedding = sentenceEmbedding,

           let firstVector = cachedVector(
               for: firstText,
               modelType: .sentence,
               embedding: embedding
           ),

           let secondVector = cachedVector(
               for: secondText,
               modelType: .sentence,
               embedding: embedding
           ) {

            return cosineSimilarity(
                firstVector,
                secondVector
            )
        }

        // MARK: - Word Embeddings

        if let embedding = wordEmbedding,

           let firstVector = cachedVector(
               for: firstText,
               modelType: .word,
               embedding: embedding
           ),

           let secondVector = cachedVector(
               for: secondText,
               modelType: .word,
               embedding: embedding
           ) {

            return cosineSimilarity(
                firstVector,
                secondVector
            )
        }

        return 0
    }

    // MARK: - Cached Embeddings

    private func cachedVector(
        for text: String,
        modelType: EmbeddingModelType,
        embedding: NLEmbedding
    ) -> [Double]? {

        let key = EmbeddingCacheKey(
            text: text,
            modelType: modelType,
            language: language.rawValue
        )

        return cache.vector(for: key) {

            embedding.vector(for: text)
        }
    }

    // MARK: - Cache Management

    var cacheStatistics: EmbeddingCacheStatistics {

        cache.statistics
    }

    func clearCache() {

        cache.clear()
    }

    // MARK: - Normalization

    private func normalize(
        _ text: String
    ) -> String {

        text
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
            .lowercased()
    }

    // MARK: - Cosine Similarity

    private func cosineSimilarity(
        _ first: [Double],
        _ second: [Double]
    ) -> Double {

        guard !first.isEmpty,
              first.count == second.count else {
            return 0
        }

        var dotProduct: Double = 0

        var firstMagnitude: Double = 0

        var secondMagnitude: Double = 0

        for index in first.indices {

            let firstValue = first[index]

            let secondValue = second[index]

            dotProduct += firstValue * secondValue

            firstMagnitude += firstValue * firstValue

            secondMagnitude += secondValue * secondValue
        }

        let denominator =
            sqrt(firstMagnitude) *
            sqrt(secondMagnitude)

        guard denominator > 0 else {
            return 0
        }

        let similarity = dotProduct / denominator

        guard similarity.isFinite else {
            return 0
        }

        return min(max(similarity, 0), 1)
    }
}
