//
//  ConnectionOpportunity.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct ConnectionOpportunity:
    Identifiable,
    Equatable,
    Sendable {

    // MARK: - Properties

    let profile: UserProfile

    let type: OpportunityType

    let matchScore: Int

    let opportunityScore: Int

    let explanation: String

    let conversationStarter: String?

    // MARK: - Identity

    var id: String {

        "\(profile.id.uuidString):\(type.rawValue)"
    }

    // MARK: - Presentation

    var title: String {

        type.title
    }

    var subtitle: String {

        type.subtitle
    }

    var icon: String {

        type.icon
    }

    var matchLevel: MatchLevel {

        MatchLevel(score: matchScore)
    }

    var rankingScore: Double {

        Double(opportunityScore) * 0.70 +
        Double(matchScore) * 0.30
    }
}
