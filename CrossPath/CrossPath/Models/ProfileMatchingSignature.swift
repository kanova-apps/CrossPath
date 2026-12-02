//
//  ProfileMatchingSignature.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct ProfileMatchingSignature:
    Equatable,
    Sendable {

    let profileID: UUID

    let profession: String

    let biography: String

    let interests: [String]

    let intents: [ConnectionIntent]

    let networkingGoals: [NetworkingGoal]

    let networkingOfferings: [NetworkingOffering]

    init(profile: UserProfile) {

        self.profileID = profile.id

        self.profession = profile.profession

        self.biography = profile.bio

        self.interests = profile.interests

        self.intents = profile.intents

        self.networkingGoals =
            NetworkingSelectionPolicy
                .normalizeGoals(profile.networkingGoals)
                .sorted {
                    $0.rawValue < $1.rawValue
                }

        self.networkingOfferings =
            NetworkingSelectionPolicy
                .normalizeOfferings(profile.networkingOfferings)
                .sorted {
                    $0.rawValue < $1.rawValue
                }
    }
}
