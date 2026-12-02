//
//  HybridScoringService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct HybridScoringService: Sendable {

    // MARK: - Configuration

    private enum Configuration {

        static let semanticWeight = 0.40

        static let complementaryWeight = 0.60

        static let minimumSemanticScore = 0.60
    }

    // MARK: - Scoring Result

    struct Result: Equatable, Sendable {

        let score: Int

        let semanticBonus: Double

        let complementaryBonus: Double
    }

    // MARK: - Calculate

    func calculate(
        ruleBasedScore: Int,
        semanticScore: Double,
        complementaryScore: Double
    ) -> Result {

        let baseline = Double(
            min(max(ruleBasedScore, 0), 100)
        )

        let semantic = normalized(semanticScore)

        let complementary = normalized(
            complementaryScore
        )

        // MARK: - Semantic Contribution

        let semanticBonus: Double

        if semantic >= Configuration.minimumSemanticScore {

            semanticBonus =
                (100 - baseline) *
                semantic *
                Configuration.semanticWeight

        } else {

            semanticBonus = 0
        }

        let semanticAdjustedScore =
            baseline + semanticBonus

        // MARK: - Complementary Contribution

        let complementaryBonus =
            (100 - semanticAdjustedScore) *
            complementary *
            Configuration.complementaryWeight

        // MARK: - Final Score

        let finalScore =
            semanticAdjustedScore +
            complementaryBonus

        return Result(
            score: Int(
                min(max(finalScore, 0), 100).rounded()
            ),
            semanticBonus: semanticBonus,
            complementaryBonus: complementaryBonus
        )
    }

    // MARK: - Normalization

    private func normalized(
        _ score: Double
    ) -> Double {

        guard score.isFinite else {
            return 0
        }

        return min(max(score, 0), 1)
    }
}
