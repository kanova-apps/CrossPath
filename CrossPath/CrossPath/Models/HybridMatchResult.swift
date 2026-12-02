//
//  HybridMatchResult.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct HybridMatchResult: Equatable, Sendable {

    // MARK: - Results

    let ruleBasedResult: MatchResult

    let semanticResult: SemanticMatchResult

    let complementaryResult: ComplementaryMatchResult

    // MARK: - Contributions

    let semanticBonus: Double

    let complementaryBonus: Double

    // MARK: - Final Score

    let score: Int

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

    // MARK: - Shared Attributes

    var sharedInterests: [String] {

        ruleBasedResult.sharedInterests
    }

    var sharedIntents: [ConnectionIntent] {

        ruleBasedResult.sharedIntents
    }

    var opportunities: [String] {

        complementaryResult.opportunities
    }

    var hasOpportunity: Bool {

        complementaryResult.hasOpportunity
    }

    var hasSemanticContribution: Bool {

        semanticBonus > 0
    }

    var hasComplementaryContribution: Bool {

        complementaryBonus > 0
    }
    
    // MARK: - Explanations

    var explanation: MatchExplanationResult {

        MatchExplanationService().explain(self)
    }
}
