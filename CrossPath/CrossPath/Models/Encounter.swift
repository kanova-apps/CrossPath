//
//  Encounter.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct Encounter:
    Identifiable,
    Codable,
    Equatable,
    Sendable {

    var id: UUID {
        profile.id
    }

    var profile: UserProfile

    let firstEncounterAt: Date

    var lastEncounterAt: Date

    var encounterCount: Int

    var matchScore: Int

    var strongestMatchScore: Int

    var lastRSSI: Int

    // MARK: - Initialization

    init(
        user: NearbyUser,
        date: Date = .now
    ) {
        self.profile = user.profile
        self.firstEncounterAt = date
        self.lastEncounterAt = date
        self.encounterCount = 1
        self.matchScore = user.matchScore
        self.strongestMatchScore = user.matchScore
        self.lastRSSI = user.rssi
    }

    // MARK: - Computed Properties

    var matchLevel: MatchLevel {
        MatchLevel(score: matchScore)
    }

    var isToday: Bool {
        Calendar.current.isDateInToday(
            lastEncounterAt
        )
    }

    var isYesterday: Bool {
        Calendar.current.isDateInYesterday(
            lastEncounterAt
        )
    }

    var encounterDescription: String {
        encounterCount == 1
            ? "1 encounter"
            : "\(encounterCount) encounters"
    }

    // MARK: - Update

    mutating func update(
        with user: NearbyUser,
        date: Date = .now,
        isNewEncounter: Bool
    ) {
        profile = user.profile
        lastEncounterAt = date
        matchScore = user.matchScore
        lastRSSI = user.rssi

        strongestMatchScore = max(
            strongestMatchScore,
            user.matchScore
        )

        if isNewEncounter {
            encounterCount += 1
        }
    }
}
