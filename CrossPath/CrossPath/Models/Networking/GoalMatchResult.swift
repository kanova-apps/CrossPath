//
//  GoalMatchResult.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct GoalMatchResult:
    Equatable,
    Sendable {

    // MARK: - Directional Matches

    let outgoingMatches: [GoalOfferingMatch]

    let incomingMatches: [GoalOfferingMatch]

    // MARK: - Directional Scores

    let outgoingScore: Double

    let incomingScore: Double

    let overallScore: Double

    // MARK: - Alignment

    var alignment: GoalAlignmentType {

        switch (
            !outgoingMatches.isEmpty,
            !incomingMatches.isEmpty
        ) {

        case (true, true):
            return .mutual

        case (true, false):
            return .outgoing

        case (false, true):
            return .incoming

        case (false, false):
            return .none
        }
    }

    // MARK: - Scores

    var score: Int {

        Int((overallScore * 100).rounded())
    }

    var outgoingPercentage: Int {

        Int((outgoingScore * 100).rounded())
    }

    var incomingPercentage: Int {

        Int((incomingScore * 100).rounded())
    }

    // MARK: - Match Information

    var hasAlignment: Bool {

        alignment != .none
    }

    var hasMutualAlignment: Bool {

        alignment == .mutual
    }

    var totalMatches: Int {

        outgoingMatches.count +
        incomingMatches.count
    }

    var directMatchCount: Int {

        outgoingMatches.filter(\.isDirectMatch).count +

        incomingMatches.filter(\.isDirectMatch).count
    }

    var relatedMatchCount: Int {

        totalMatches - directMatchCount
    }

    var hasDirectMatch: Bool {

        directMatchCount > 0
    }

    var strongestOutgoingMatch: GoalOfferingMatch? {

        outgoingMatches.max {

            $0.strength < $1.strength
        }
    }

    var strongestIncomingMatch: GoalOfferingMatch? {

        incomingMatches.max {

            $0.strength < $1.strength
        }
    }

    // MARK: - Empty Result

    static let zero = GoalMatchResult(
        outgoingMatches: [],
        incomingMatches: [],
        outgoingScore: 0,
        incomingScore: 0,
        overallScore: 0
    )
}
