//
//  GoalMatchingService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct GoalMatchingService: Sendable {

    // MARK: - Configuration

    private let rules: [GoalMatchingRule]

    private let oneWayWeight: Double = 0.80

    // MARK: - Initialization

    init(
        rules: [GoalMatchingRule]? = nil
    ) {

        self.rules = rules ?? Self.defaultRules
    }

    // MARK: - Public Matching

    func match(
        currentUser: UserProfile,
        nearbyUser: UserProfile
    ) -> GoalMatchResult {

        guard currentUser.id != nearbyUser.id else {

            return .zero
        }

        let currentGoals =
            NetworkingSelectionPolicy.normalizeGoals(
                currentUser.networkingGoals
            )

        let currentOfferings =
            NetworkingSelectionPolicy.normalizeOfferings(
                currentUser.networkingOfferings
            )

        let nearbyGoals =
            NetworkingSelectionPolicy.normalizeGoals(
                nearbyUser.networkingGoals
            )

        let nearbyOfferings =
            NetworkingSelectionPolicy.normalizeOfferings(
                nearbyUser.networkingOfferings
            )

        // My goals against their offerings.

        let outgoingMatches = findMatches(
            goals: currentGoals,
            offerings: nearbyOfferings
        )

        // Their goals against my offerings.

        let incomingMatches = findMatches(
            goals: nearbyGoals,
            offerings: currentOfferings
        )

        let outgoingScore = directionalScore(
            matches: outgoingMatches,
            goalCount: currentGoals.count
        )

        let incomingScore = directionalScore(
            matches: incomingMatches,
            goalCount: nearbyGoals.count
        )

        let overallScore = calculateOverallScore(
            outgoingScore: outgoingScore,
            incomingScore: incomingScore
        )

        return GoalMatchResult(
            outgoingMatches: outgoingMatches,
            incomingMatches: incomingMatches,
            outgoingScore: outgoingScore,
            incomingScore: incomingScore,
            overallScore: overallScore
        )
    }
}

// MARK: - Directional Matching

private extension GoalMatchingService {

    nonisolated func findMatches(
        goals: [NetworkingGoal],
        offerings: [NetworkingOffering]
    ) -> [GoalOfferingMatch] {

        guard !goals.isEmpty,
              !offerings.isEmpty else {

            return []
        }

        let availableOfferings = Set(offerings)

        var matches: [GoalOfferingMatch] = []

        for goal in goals {

            let matchingRules = rules.filter {

                $0.goal == goal &&

                availableOfferings.contains(
                    $0.offering
                ) &&

                $0.strength > 0
            }

            let sortedRules = matchingRules.sorted {

                if $0.strength != $1.strength {

                    return $0.strength > $1.strength
                }

                return $0.offering.rawValue <
                    $1.offering.rawValue
            }

            guard let bestRule = sortedRules.first else {

                continue
            }

            matches.append(
                GoalOfferingMatch(
                    goal: bestRule.goal,
                    offering: bestRule.offering,
                    strength: bestRule.strength
                )
            )
        }

        return matches.sorted {

            if $0.strength != $1.strength {

                return $0.strength > $1.strength
            }

            return $0.id < $1.id
        }
    }
}


// MARK: - Scoring

private extension GoalMatchingService {

    nonisolated func directionalScore(
        matches: [GoalOfferingMatch],
        goalCount: Int
    ) -> Double {

        guard goalCount > 0 else {

            return 0
        }

        let totalStrength = matches.reduce(0.0) {

            $0 + $1.strength
        }

        let score = totalStrength /
            Double(goalCount)

        return min(max(score, 0), 1)
    }

    nonisolated func calculateOverallScore(
        outgoingScore: Double,
        incomingScore: Double
    ) -> Double {

        let score: Double

        switch (
            outgoingScore > 0,
            incomingScore > 0
        ) {

        case (true, true):

            score = (
                outgoingScore +
                incomingScore
            ) / 2.0

        case (true, false):

            score = outgoingScore *
                oneWayWeight

        case (false, true):

            score = incomingScore *
                oneWayWeight

        case (false, false):

            score = 0
        }

        return min(max(score, 0), 1)
    }
}
// MARK: - Default Rules

nonisolated extension GoalMatchingService {

    private static let defaultRules: [GoalMatchingRule] =

        directRules + relatedRules

    // MARK: - Direct Matches

    private static let directRules: [GoalMatchingRule] = [

        // Career

        .init(
            goal: .jobOpportunity,
            offering: .jobOpportunities
        ),

        .init(
            goal: .hiringTalent,
            offering: .professionalTalent
        ),

        .init(
            goal: .careerAdvice,
            offering: .careerGuidance
        ),

        .init(
            goal: .professionalNetworking,
            offering: .professionalNetworking
        ),

        // Startup

        .init(
            goal: .cofounder,
            offering: .cofounding
        ),

        .init(
            goal: .technicalCofounder,
            offering: .technicalCofounding
        ),

        .init(
            goal: .investor,
            offering: .investment
        ),

        .init(
            goal: .startupOpportunity,
            offering: .startupOpportunities
        ),

        .init(
            goal: .businessPartner,
            offering: .businessPartnership
        ),

        // Collaboration

        .init(
            goal: .projectCollaborator,
            offering: .projectCollaboration
        ),

        .init(
            goal: .technicalExpertise,
            offering: .technicalExpertise
        ),

        .init(
            goal: .designExpertise,
            offering: .designExpertise
        ),

        .init(
            goal: .marketingExpertise,
            offering: .marketingExpertise
        ),

        .init(
            goal: .researchCollaborator,
            offering: .researchCollaboration
        ),

        // Learning

        .init(
            goal: .mentor,
            offering: .mentorship
        ),

        .init(
            goal: .mentee,
            offering: .willingnessToLearn
        ),

        .init(
            goal: .studyPartner,
            offering: .studyCollaboration
        ),

        .init(
            goal: .skillDevelopment,
            offering: .skillTraining
        ),

        // Community

        .init(
            goal: .communityConnection,
            offering: .communitySupport
        ),

        .init(
            goal: .volunteering,
            offering: .volunteerOpportunities
        ),

        // Personal

        .init(
            goal: .friendship,
            offering: .friendship
        ),

        .init(
            goal: .travelCompanion,
            offering: .travelCompanionship
        ),

        .init(
            goal: .sportsPartner,
            offering: .sportsCompanionship
        )
    ]

    // MARK: - Related Matches

    private static let relatedRules: [GoalMatchingRule] = [

        // Career

        .init(
            goal: .careerAdvice,
            offering: .mentorship,
            strength: 0.85
        ),

        .init(
            goal: .professionalNetworking,
            offering: .careerGuidance,
            strength: 0.70
        ),

        .init(
            goal: .jobOpportunity,
            offering: .startupOpportunities,
            strength: 0.70
        ),

        // Startup

        .init(
            goal: .cofounder,
            offering: .technicalCofounding,
            strength: 0.85
        ),

        .init(
            goal: .cofounder,
            offering: .businessPartnership,
            strength: 0.70
        ),

        .init(
            goal: .technicalCofounder,
            offering: .technicalExpertise,
            strength: 0.70
        ),

        .init(
            goal: .startupOpportunity,
            offering: .cofounding,
            strength: 0.85
        ),

        .init(
            goal: .startupOpportunity,
            offering: .technicalCofounding,
            strength: 0.85
        ),

        .init(
            goal: .businessPartner,
            offering: .cofounding,
            strength: 0.85
        ),

        // Collaboration

        .init(
            goal: .projectCollaborator,
            offering: .technicalExpertise,
            strength: 0.70
        ),

        .init(
            goal: .projectCollaborator,
            offering: .designExpertise,
            strength: 0.70
        ),

        .init(
            goal: .projectCollaborator,
            offering: .marketingExpertise,
            strength: 0.70
        ),

        .init(
            goal: .projectCollaborator,
            offering: .researchCollaboration,
            strength: 0.85
        ),

        .init(
            goal: .technicalExpertise,
            offering: .technicalCofounding,
            strength: 0.85
        ),

        // Learning

        .init(
            goal: .mentor,
            offering: .careerGuidance,
            strength: 0.85
        ),

        .init(
            goal: .mentor,
            offering: .skillTraining,
            strength: 0.70
        ),

        .init(
            goal: .skillDevelopment,
            offering: .mentorship,
            strength: 0.85
        ),

        .init(
            goal: .skillDevelopment,
            offering: .studyCollaboration,
            strength: 0.70
        ),

        .init(
            goal: .studyPartner,
            offering: .willingnessToLearn,
            strength: 0.70
        ),

        // Community

        .init(
            goal: .communityConnection,
            offering: .volunteerOpportunities,
            strength: 0.85
        )
    ]
}
