//
//  OpportunityDiscoveryService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct OpportunityDiscoveryService: Sendable {

    // MARK: - Configuration

    private enum Configuration {

        static let minimumOpportunityScore = 75

        static let minimumNetworkingScore = 75

        static let maximumOpportunities = 20
    }

    // MARK: - Dependencies

    private let goalOpportunityService:
        GoalOpportunityService

    // MARK: - Initialization

    init(
        goalOpportunityService:
            GoalOpportunityService = .init()
    ) {

        self.goalOpportunityService =
            goalOpportunityService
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

        let complementary =
            matchResult.complementaryResult

        let explanation =
            matchResult.explanation

        // MARK: - Explicit Goal Opportunities

        var opportunities =
            goalOpportunityService.discover(
                currentUser: currentUser,
                nearbyUser: nearbyUser,
                matchResult: matchResult
            )

        var existingTypes = Set(
            opportunities.map(\.type)
        )

        // MARK: - Complementary Opportunities

        if complementary.hasOpportunity,

           complementary.percentage >=
                Configuration.minimumOpportunityScore {

            let types = Set(
                complementary.opportunityTypes
            )

            for type in types {

                // Explicit goal opportunities take priority.

                guard existingTypes.insert(type).inserted else {

                    continue
                }

                opportunities.append(
                    ConnectionOpportunity(
                        profile: nearbyUser,
                        type: type,
                        matchScore: matchResult.score,
                        opportunityScore:
                            complementary.percentage,
                        explanation: type.subtitle,
                        conversationStarter:
                            explanation.conversationStarter
                    )
                )
            }
        }

        // MARK: - Professional Networking

        if opportunities.isEmpty,

           matchResult.score >=
                Configuration.minimumNetworkingScore,

           matchResult.sharedIntents.contains(.professional) {

            opportunities.append(
                ConnectionOpportunity(
                    profile: nearbyUser,
                    type: .professionalNetworking,
                    matchScore: matchResult.score,
                    opportunityScore: matchResult.score,
                    explanation: explanation.summary,
                    conversationStarter:
                        explanation.conversationStarter
                )
            )
        }

        return rank(opportunities)
    }

    // MARK: - Ranking

    func rank(
        _ opportunities: [ConnectionOpportunity]
    ) -> [ConnectionOpportunity] {

        let sorted = opportunities.sorted {

            if $0.rankingScore != $1.rankingScore {

                return $0.rankingScore >
                    $1.rankingScore
            }

            if $0.opportunityScore != $1.opportunityScore {

                return $0.opportunityScore >
                    $1.opportunityScore
            }

            if $0.matchScore != $1.matchScore {

                return $0.matchScore >
                    $1.matchScore
            }

            return $0.id < $1.id
        }

        var seenIDs: Set<String> = []

        let unique = sorted.filter {

            seenIDs.insert($0.id).inserted
        }

        return Array(
            unique.prefix(
                Configuration.maximumOpportunities
            )
        )
    }

    // MARK: - Filtering

    func filter(
        _ opportunities: [ConnectionOpportunity],
        by type: OpportunityType?
    ) -> [ConnectionOpportunity] {

        guard let type else {

            return opportunities
        }

        return opportunities.filter {

            $0.type == type
        }
    }

    // MARK: - Available Types

    func availableTypes(
        in opportunities: [ConnectionOpportunity]
    ) -> [OpportunityType] {

        let types = Set(
            opportunities.map(\.type)
        )

        return OpportunityType.allCases.filter {

            types.contains($0)
        }
    }
}
