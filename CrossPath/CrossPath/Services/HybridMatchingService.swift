//
//  HybridMatchingService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated final class HybridMatchingService {

    // MARK: - Properties

    private let matchingService: MatchingService

    private let semanticService:
        ProfileSemanticMatchingService

    private let complementaryService:
        ComplementaryMatchingService

    private let goalMatchingService:
        GoalMatchingService

    private let scoringService:
        HybridScoringService

    // MARK: - Initialization

    init(
        matchingService: MatchingService = .init(),
        semanticService:
            ProfileSemanticMatchingService? = nil,
        complementaryService:
            ComplementaryMatchingService = .init(),
        scoringService:
            HybridScoringService = .init(),
        goalMatchingService:
            GoalMatchingService = .init()
    ) {

        self.matchingService = matchingService

        self.semanticService =
            semanticService ??
            ProfileSemanticMatchingService()

        self.complementaryService =
            complementaryService

        self.scoringService =
            scoringService

        self.goalMatchingService =
            goalMatchingService
    }
    
    
    func calculateMatch(
        currentUser: UserProfile,
        nearbyUser: UserProfile
    ) -> Int {
        match(
            currentUser: currentUser,
            nearbyUser: nearbyUser
        ).score
    }

    // MARK: - Availability

    var isSemanticMatchingAvailable: Bool {

        semanticService.isAvailable
    }

    // MARK: - Cache Management

    var embeddingCacheStatistics:
        EmbeddingCacheStatistics {

        semanticService.cacheStatistics
    }

    func clearEmbeddingCache() {

        semanticService.clearCache()
    }

    // MARK: - Hybrid Matching

    func match(
        currentUser: UserProfile,
        nearbyUser: UserProfile
    ) -> HybridMatchResult {

        // MARK: - Rule-Based Matching

        let ruleBasedResult =
            matchingService.matchResult(
                currentUser: currentUser,
                nearbyUser: nearbyUser
            )

        // MARK: - Semantic Matching

        let semanticResult: SemanticMatchResult

        if semanticService.isAvailable {

            semanticResult =
                semanticService.match(
                    currentUser: currentUser,
                    nearbyUser: nearbyUser
                )

        } else {

            semanticResult = .zero
        }

        // MARK: - Complementary Matching

        let complementaryResult =
            complementaryService.match(
                currentUser: currentUser,
                nearbyUser: nearbyUser
            )

        // MARK: - Goal Matching

        let goalResult =
            goalMatchingService.match(
                currentUser: currentUser,
                nearbyUser: nearbyUser
            )

        // MARK: - Hybrid Scoring

        let scoringResult =
            scoringService.calculate(
                ruleBasedScore:
                    ruleBasedResult.score,
                semanticScore:
                    semanticResult.overallScore,
                complementaryScore:
                    complementaryResult.score,
                goalScore:
                    goalResult.overallScore
            )

        // MARK: - Result

        return HybridMatchResult(
            ruleBasedResult: ruleBasedResult,
            semanticResult: semanticResult,
            complementaryResult: complementaryResult,
            goalResult: goalResult,
            semanticBonus: scoringResult.semanticBonus,
            complementaryBonus:
                scoringResult.complementaryBonus,
            goalBonus: scoringResult.goalBonus,
            score: scoringResult.score
        )
    }
}
