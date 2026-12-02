//
//  FavouriteProfile.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct FavouriteProfile:
    Identifiable,
    Codable,
    Equatable,
    Sendable {

    var id: UUID {
        profile.id
    }

    var profile: UserProfile

    let savedAt: Date

    var lastSeenAt: Date

    var matchScore: Int

    // MARK: - Initialization

    init(
        profile: UserProfile,
        matchScore: Int,
        lastSeenAt: Date,
        savedAt: Date = .now
    ) {
        self.profile = profile
        self.matchScore = matchScore
        self.lastSeenAt = lastSeenAt
        self.savedAt = savedAt
    }

    init(user: NearbyUser) {
        self.init(
            profile: user.profile,
            matchScore: user.matchScore,
            lastSeenAt: user.lastSeen
        )
    }

    init(encounter: Encounter) {
        self.init(
            profile: encounter.profile,
            matchScore: encounter.matchScore,
            lastSeenAt: encounter.lastEncounterAt
        )
    }

    // MARK: - Computed Properties

    var matchLevel: MatchLevel {
        MatchLevel(score: matchScore)
    }

    // MARK: - Update

    mutating func update(with user: NearbyUser) {

        guard user.profile.id == id,
              user.lastSeen >= lastSeenAt else {
            return
        }

        profile = user.profile

        matchScore = user.matchScore

        lastSeenAt = user.lastSeen
    }
}
