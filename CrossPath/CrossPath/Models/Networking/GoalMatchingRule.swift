//
//  GoalMatchingRule.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct GoalMatchingRule:
    Equatable,
    Sendable {

    let goal: NetworkingGoal

    let offering: NetworkingOffering

    let strength: Double

    init(
        goal: NetworkingGoal,
        offering: NetworkingOffering,
        strength: Double = 1.0
    ) {

        self.goal = goal

        self.offering = offering

        self.strength = strength.isFinite
            ? min(max(strength, 0), 1)
            : 0
    }

    var isDirectMatch: Bool {

        strength == 1.0
    }
}
