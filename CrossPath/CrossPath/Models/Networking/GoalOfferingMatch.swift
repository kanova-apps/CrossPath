//
//  GoalOfferingMatch.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct GoalOfferingMatch:
    Identifiable,
    Equatable,
    Sendable {

    let goal: NetworkingGoal

    let offering: NetworkingOffering

    let strength: Double

    // MARK: - Identity

    var id: String {

        "\(goal.rawValue):\(offering.rawValue)"
    }

    // MARK: - Computed Properties

    var percentage: Int {

        Int((strength * 100).rounded())
    }

    var isDirectMatch: Bool {

        strength == 1.0
    }

    var title: String {

        goal.title
    }

    var explanation: String {

        if isDirectMatch {

            return """
                \(offering.title) directly aligns with \
                the goal of finding \(goal.title).
                """
        }

        return """
            \(offering.title) may help with \
            the goal of finding \(goal.title).
            """
    }
}
