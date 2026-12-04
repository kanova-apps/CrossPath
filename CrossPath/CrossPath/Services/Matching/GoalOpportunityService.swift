//
//  GoalOpportunityService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct GoalOpportunityService: Sendable {

    // MARK: - Configuration

    private enum Configuration {

        static let minimumMatchStrength = 0.85
    }

    // MARK: - Discover

    func discover(
        currentUser: UserProfile,
        nearbyUser: UserProfile,
        matchResult: HybridMatchResult
    ) -> [ConnectionOpportunity] {

        guard currentUser.id != nearbyUser.id else {

            return []
        }

        let goalResult = matchResult.goalResult

        guard goalResult.hasAlignment else {

            return []
        }

        var opportunities: [ConnectionOpportunity] = []

        // MARK: - Outgoing Opportunities

        for match in goalResult.outgoingMatches {

            guard match.strength >=
                    Configuration.minimumMatchStrength else {

                continue
            }

            opportunities.append(
                makeOpportunity(
                    match: match,
                    nearbyUser: nearbyUser,
                    matchScore: matchResult.score,
                    isOutgoing: true
                )
            )
        }

        // MARK: - Incoming Opportunities

        for match in goalResult.incomingMatches {

            guard match.strength >=
                    Configuration.minimumMatchStrength else {

                continue
            }

            opportunities.append(
                makeOpportunity(
                    match: match,
                    nearbyUser: nearbyUser,
                    matchScore: matchResult.score,
                    isOutgoing: false
                )
            )
        }

        return mergeOpportunities(opportunities)
    }
}

// MARK: - Opportunity Mapping

nonisolated private extension GoalOpportunityService {

    func opportunityType(
        for goal: NetworkingGoal,
        isOutgoing: Bool
    ) -> OpportunityType {

        switch goal {

        // MARK: - Career

        case .jobOpportunity:

            return isOutgoing
                ? .careerOpportunity
                : .talentRecruitment

        case .hiringTalent:

            return isOutgoing
                ? .talentRecruitment
                : .careerOpportunity

        case .careerAdvice:

            return .mentorship

        case .professionalNetworking:

            return .professionalNetworking

        // MARK: - Startup

        case .cofounder,
             .technicalCofounder,
             .startupOpportunity:

            return .startupCollaboration

        case .investor:

            return .investment

        case .businessPartner:

            return .businessPartnership

        // MARK: - Collaboration

        case .projectCollaborator:

            return .productDevelopment

        case .technicalExpertise:

            return .technologyCollaboration

        case .designExpertise:

            return .creativeCollaboration

        case .marketingExpertise:

            return .marketingCollaboration

        case .researchCollaborator:

            return .researchCollaboration

        // MARK: - Learning

        case .mentor,
             .mentee:

            return .mentorship

        case .studyPartner,
             .skillDevelopment:

            return .education

        // MARK: - Community

        case .communityConnection,
             .volunteering:

            return .communityConnection

        // MARK: - Personal

        case .friendship:

            return .friendship

        case .travelCompanion:

            return .travelCompanionship

        case .sportsPartner:

            return .sportsActivity
        }
    }
}

// MARK: - Opportunity Creation

nonisolated private extension GoalOpportunityService {

    func makeOpportunity(
        match: GoalOfferingMatch,
        nearbyUser: UserProfile,
        matchScore: Int,
        isOutgoing: Bool
    ) -> ConnectionOpportunity {

        let type = opportunityType(
            for: match.goal,
            isOutgoing: isOutgoing
        )

        return ConnectionOpportunity(
            profile: nearbyUser,
            type: type,
            matchScore: matchScore,
            opportunityScore: match.percentage,
            explanation: explanation(
                for: match,
                isOutgoing: isOutgoing
            ),
            conversationStarter: conversationStarter(
                for: match,
                isOutgoing: isOutgoing
            )
        )
    }

    func explanation(
        for match: GoalOfferingMatch,
        isOutgoing: Bool
    ) -> String {

        if isOutgoing {

            if match.isDirectMatch {

                return """
                    Their selected offering of \
                    \(match.offering.title) aligns \
                    with your goal: \(match.goal.title).
                    """
            }

            return """
                Their offering of \(match.offering.title) \
                may help with your goal: \(match.goal.title).
                """
        }

        if match.isDirectMatch {

            return """
                Your selected offering of \
                \(match.offering.title) aligns \
                with their goal: \(match.goal.title).
                """
        }

        return """
            Your offering of \(match.offering.title) \
            may help with their goal: \(match.goal.title).
            """
    }

    func conversationStarter(
        for match: GoalOfferingMatch,
        isOutgoing: Bool
    ) -> String {

        if isOutgoing {

            return """
                I noticed you selected \(match.offering.title) \
                as an offering. I'd love to learn more \
                and explore whether we could connect.
                """
        }

        return """
            I noticed your networking goal is \
            \(match.goal.title). Would you be \
            interested in discussing how I might help?
            """
    }
}

// MARK: - Merge Opportunities

nonisolated private extension GoalOpportunityService {

    func mergeOpportunities(
        _ opportunities: [ConnectionOpportunity]
    ) -> [ConnectionOpportunity] {

        let grouped = Dictionary(
            grouping: opportunities,
            by: \.id
        )

        return grouped.values.compactMap {

            mergeGroup($0)

        }.sorted {

            if $0.opportunityScore != $1.opportunityScore {

                return $0.opportunityScore >
                    $1.opportunityScore
            }

            return $0.id < $1.id
        }
    }

    func mergeGroup(
        _ opportunities: [ConnectionOpportunity]
    ) -> ConnectionOpportunity? {

        let sorted = opportunities.sorted {

            if $0.opportunityScore != $1.opportunityScore {

                return $0.opportunityScore >
                    $1.opportunityScore
            }

            return $0.explanation < $1.explanation
        }

        guard let strongest = sorted.first else {

            return nil
        }

        var seen = Set<String>()

        let explanations = sorted
            .map(\.explanation)
            .filter {

                seen.insert($0).inserted
            }

        return ConnectionOpportunity(
            profile: strongest.profile,
            type: strongest.type,
            matchScore: strongest.matchScore,
            opportunityScore: strongest.opportunityScore,
            explanation: explanations.joined(separator: "\n\n"),
            conversationStarter:
                strongest.conversationStarter
        )
    }
}
