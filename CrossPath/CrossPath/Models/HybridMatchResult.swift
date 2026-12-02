//
//  HybridMatchResult.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct HybridMatchResult:
    Equatable,
    Sendable {

    // MARK: - Results

    let ruleBasedResult: MatchResult

    let semanticResult: SemanticMatchResult

    let complementaryResult: ComplementaryMatchResult

    let goalResult: GoalMatchResult

    // MARK: - Contributions

    let semanticBonus: Double

    let complementaryBonus: Double

    let goalBonus: Double

    // MARK: - Final Score

    let score: Int

    // MARK: - Initialization

    init(
        ruleBasedResult: MatchResult,
        semanticResult: SemanticMatchResult,
        complementaryResult: ComplementaryMatchResult,
        goalResult: GoalMatchResult = .zero,
        semanticBonus: Double,
        complementaryBonus: Double,
        goalBonus: Double = 0,
        score: Int
    ) {

        self.ruleBasedResult = ruleBasedResult

        self.semanticResult = semanticResult

        self.complementaryResult = complementaryResult

        self.goalResult = goalResult

        self.semanticBonus = semanticBonus

        self.complementaryBonus = complementaryBonus

        self.goalBonus = goalBonus

        self.score = score
    }

    // MARK: - Match Level

    var level: MatchLevel {

        MatchLevel(score: score)
    }

    // MARK: - Compatibility

    var ruleBasedScore: Int {

        ruleBasedResult.score
    }

    var semanticScore: Int {

        semanticResult.score
    }

    var complementaryScore: Int {

        complementaryResult.percentage
    }

    var goalScore: Int {

        goalResult.score
    }

    // MARK: - Shared Attributes

    var sharedInterests: [String] {

        ruleBasedResult.sharedInterests
    }

    var sharedIntents: [ConnectionIntent] {

        ruleBasedResult.sharedIntents
    }

    // MARK: - Opportunities

    var opportunities: [String] {

        complementaryResult.opportunities
    }

    var hasOpportunity: Bool {

        complementaryResult.hasOpportunity
    }

    // MARK: - Goal Alignment

    var goalAlignment: GoalAlignmentType {

        goalResult.alignment
    }

    var hasGoalAlignment: Bool {

        goalResult.hasAlignment
    }

    var hasMutualGoalAlignment: Bool {

        goalResult.hasMutualAlignment
    }

    // MARK: - Contributions

    var hasSemanticContribution: Bool {

        semanticBonus > 0
    }

    var hasComplementaryContribution: Bool {

        complementaryBonus > 0
    }

    var hasGoalContribution: Bool {

        goalBonus > 0
    }

    // MARK: - Explanations

    var explanation: MatchExplanationResult {

        MatchExplanationService().explain(self)
    }
}
