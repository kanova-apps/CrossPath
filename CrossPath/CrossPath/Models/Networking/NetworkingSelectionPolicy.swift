//
//  NetworkingSelectionPolicy.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated enum NetworkingSelectionPolicy {

    // MARK: - Limits

    static let maximumGoals = 5

    static let maximumOfferings = 5

    // MARK: - Normalize Goals

    static func normalizeGoals(
        _ goals: [NetworkingGoal]
    ) -> [NetworkingGoal] {

        unique(
            goals,
            limit: maximumGoals
        )
    }

    // MARK: - Normalize Offerings

    static func normalizeOfferings(
        _ offerings: [NetworkingOffering]
    ) -> [NetworkingOffering] {

        unique(
            offerings,
            limit: maximumOfferings
        )
    }

    // MARK: - Selection Validation

    static func canAddGoal(
        _ goal: NetworkingGoal,
        to goals: [NetworkingGoal]
    ) -> Bool {

        let normalized = normalizeGoals(goals)

        return !normalized.contains(goal) &&
            normalized.count < maximumGoals
    }

    static func canAddOffering(
        _ offering: NetworkingOffering,
        to offerings: [NetworkingOffering]
    ) -> Bool {

        let normalized = normalizeOfferings(offerings)

        return !normalized.contains(offering) &&
            normalized.count < maximumOfferings
    }

    // MARK: - Unique Values

    private static func unique<T: Hashable>(
        _ values: [T],
        limit: Int
    ) -> [T] {

        var seen = Set<T>()

        var result: [T] = []

        for value in values {

            guard result.count < limit else {

                break
            }

            guard seen.insert(value).inserted else {

                continue
            }

            result.append(value)
        }

        return result
    }
}
