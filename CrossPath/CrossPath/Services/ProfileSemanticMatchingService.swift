//
//  ProfileSemanticMatchingService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated final class ProfileSemanticMatchingService {

    // MARK: - Configuration

    private enum Configuration {

        static let interestWeight = 0.50

        static let professionWeight = 0.30

        static let biographyWeight = 0.20

        static let minimumInterestSimilarity = 0.60
    }

    // MARK: - Properties

    private let semanticService: SemanticMatchingService

    // MARK: - Initialization

    init(
        semanticService: SemanticMatchingService? = nil
    ) {

        self.semanticService =
            semanticService ?? SemanticMatchingService()
    }

    // MARK: - Availability

    var isAvailable: Bool {

        semanticService.isAvailable
    }
    
    // MARK: - Cache Management

    var cacheStatistics: EmbeddingCacheStatistics {

        semanticService.cacheStatistics
    }

    func clearCache() {

        semanticService.clearCache()
    }

    // MARK: - Profile Matching

    func match(
        currentUser: UserProfile,
        nearbyUser: UserProfile
    ) -> SemanticMatchResult {

        let interestScore = interestSimilarity(
            currentUser.interests,
            nearbyUser.interests
        )

        let professionScore = professionSimilarity(
            currentUser.profession,
            nearbyUser.profession
        )

        let biographyScore = biographySimilarity(
            currentUser.bio,
            nearbyUser.bio
        )

        let overallScore =
            interestScore * Configuration.interestWeight +
            professionScore * Configuration.professionWeight +
            biographyScore * Configuration.biographyWeight

        return SemanticMatchResult(
            interestScore: interestScore,
            professionScore: professionScore,
            biographyScore: biographyScore,
            overallScore: min(max(overallScore, 0), 1)
        )
    }

    // MARK: - Interest Similarity

    func interestSimilarity(
        _ first: [String],
        _ second: [String]
    ) -> Double {

        let firstInterests = normalizedInterests(first)

        let secondInterests = normalizedInterests(second)

        guard !firstInterests.isEmpty,
              !secondInterests.isEmpty else {
            return 0
        }

        let similarityMatrix = firstInterests.map { interest in

            secondInterests.map { candidate in

                semanticService.similarity(
                    between: interest,
                    and: candidate
                )
            }
        }

        let forwardScore = similarityMatrix.reduce(0.0) {
            total, scores in

            total + acceptedSimilarity(
                scores.max() ?? 0
            )
        }

        let reverseScore = secondInterests.indices.reduce(0.0) {
            total, index in

            let bestScore = similarityMatrix
                .map { $0[index] }
                .max() ?? 0

            return total + acceptedSimilarity(bestScore)
        }

        let totalCount =
            firstInterests.count +
            secondInterests.count

        return (forwardScore + reverseScore) /
            Double(totalCount)
    }

    // MARK: - Profession Similarity

    func professionSimilarity(
        _ first: String,
        _ second: String
    ) -> Double {

        semanticService.similarity(
            between: first,
            and: second
        )
    }

    // MARK: - Biography Similarity

    func biographySimilarity(
        _ first: String,
        _ second: String
    ) -> Double {

        semanticService.similarity(
            between: first,
            and: second
        )
    }

    // MARK: - Helpers

    private func acceptedSimilarity(
        _ score: Double
    ) -> Double {

        guard score >=
                Configuration.minimumInterestSimilarity else {
            return 0
        }

        return score
    }

    private func normalizedInterests(
        _ interests: [String]
    ) -> [String] {

        let normalized = interests.map { interest in

            interest
                .split(whereSeparator: \.isWhitespace)
                .joined(separator: " ")
                .lowercased()
        }
        .filter {
            !$0.isEmpty
        }

        return Array(Set(normalized)).sorted()
    }
}
