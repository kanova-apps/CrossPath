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

        static let goalWeight = 0.70

        static let minimumSemanticScore = 0.60
    }

    // MARK: - Scoring Result

    struct Result: Equatable, Sendable {

        let score: Int

        let semanticBonus: Double

        let complementaryBonus: Double

        let goalBonus: Double

        init(
            score: Int,
            semanticBonus: Double,
            complementaryBonus: Double,
            goalBonus: Double = 0
        ) {

            self.score = score

            self.semanticBonus = semanticBonus

            self.complementaryBonus =
                complementaryBonus

            self.goalBonus = goalBonus
        }
    }

    // MARK: - Calculate

    func calculate(
        ruleBasedScore: Int,
        semanticScore: Double,
        complementaryScore: Double,
        goalScore: Double = 0
    ) -> Result {

        let baseline = Double(
            min(max(ruleBasedScore, 0), 100)
        )

        let semantic = normalized(
            semanticScore
        )

        let complementary = normalized(
            complementaryScore
        )

        let goal = normalized(
            goalScore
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

        let complementaryAdjustedScore =
            semanticAdjustedScore +
            complementaryBonus

        // MARK: - Goal Contribution

        let goalBonus =
            (100 - complementaryAdjustedScore) *
            goal *
            Configuration.goalWeight

        // MARK: - Final Score

        let finalScore =
            complementaryAdjustedScore +
            goalBonus

        return Result(
            score: Int(
                min(max(finalScore, 0), 100).rounded()
            ),
            semanticBonus: semanticBonus,
            complementaryBonus: complementaryBonus,
            goalBonus: goalBonus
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
