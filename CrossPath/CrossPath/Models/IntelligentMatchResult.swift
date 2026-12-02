//
//  IntelligentMatchResult.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct IntelligentMatchResult:
    Identifiable,
    Equatable,
    Sendable {

    let profileID: UUID

    let currentSignature: ProfileMatchingSignature

    let nearbySignature: ProfileMatchingSignature

    let hybridResult: HybridMatchResult

    let explanation: MatchExplanationResult

    let opportunities: [ConnectionOpportunity]

    var id: UUID {

        profileID
    }

    var score: Int {

        hybridResult.score
    }

    var level: MatchLevel {

        hybridResult.level
    }

    var hasOpportunity: Bool {

        !opportunities.isEmpty
    }

    var sharedInterests: [String] {

        hybridResult.sharedInterests
    }

    var sharedIntents: [ConnectionIntent] {

        hybridResult.sharedIntents
    }
    
    // MARK: - Presentation Refresh

    func updatingProfile(
        _ profile: UserProfile
    ) -> IntelligentMatchResult {

        guard profile.id == profileID,

              ProfileMatchingSignature(profile: profile)
                == nearbySignature else {

            return self
        }

        let updatedOpportunities = opportunities.map {

            ConnectionOpportunity(
                profile: profile,
                type: $0.type,
                matchScore: $0.matchScore,
                opportunityScore: $0.opportunityScore,
                explanation: $0.explanation,
                conversationStarter: $0.conversationStarter
            )
        }

        return IntelligentMatchResult(
            profileID: profileID,
            currentSignature: currentSignature,
            nearbySignature: nearbySignature,
            hybridResult: hybridResult,
            explanation: explanation,
            opportunities: updatedOpportunities
        )
    }
}

extension IntelligentMatchResult {
    
    // MARK: - Goal Alignment

    var goalResult: GoalMatchResult {

        hybridResult.goalResult
    }

    var goalScore: Int {

        hybridResult.goalScore
    }

    var goalAlignment: GoalAlignmentType {

        hybridResult.goalAlignment
    }

    var hasGoalAlignment: Bool {

        hybridResult.hasGoalAlignment
    }

    var hasMutualGoalAlignment: Bool {

        hybridResult.hasMutualGoalAlignment
    }

    var outgoingGoalMatches: [GoalOfferingMatch] {

        goalResult.outgoingMatches
    }

    var incomingGoalMatches: [GoalOfferingMatch] {

        goalResult.incomingMatches
    }
}
