//
//  MatchExplanationResult.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct MatchExplanationResult:
    Equatable,
    Sendable {

    let explanations: [MatchExplanation]

    let conversationStarter: String?

    var primaryExplanation: MatchExplanation? {

        explanations.first
    }

    var hasOpportunity: Bool {

        explanations.contains {

            $0.type == .complementaryRoles
        }
    }

    var hasMeaningfulExplanation: Bool {

        explanations.contains {

            $0.type != .general
        }
    }

    var summary: String {

        primaryExplanation?.message ??
            "Explore a new connection."
    }

    static let empty = MatchExplanationResult(
        explanations: [],
        conversationStarter: nil
    )
}
