//
//  BluetoothProfilePayload.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-02.
//

import Foundation

nonisolated struct BluetoothProfilePayload: Codable, Sendable {

    // MARK: - Version

    static let currentVersion = 1

    let version: Int

    // MARK: - Identity

    let id: UUID
    let name: String

    // MARK: - Profile

    let profession: String?
    let bio: String?
    let interests: [String]?
    let intents: [ConnectionIntent]
    let availability: UserAvailability?

    // MARK: - Networking

    let networkingGoals: [NetworkingGoal]?
    let networkingOfferings: [NetworkingOffering]?

    let eventPresence: EventPresence?

    // MARK: - Coding Keys

    enum CodingKeys: String, CodingKey {

        case eventPresence = "e"
        case version = "v"
        case id = "i"
        case name = "n"
        case profession = "p"
        case bio = "b"
        case interests = "t"
        case intents = "c"
        case availability = "a"
        case networkingGoals = "g"
        case networkingOfferings = "o"
    }

    // MARK: - Initialization

    init(profile: UserProfile) {

        version = Self.currentVersion

        id = profile.id

        name = profile.name

        profession = profile.profession.isEmpty
            ? nil
            : profile.profession

        bio = profile.bio.isEmpty
            ? nil
            : profile.bio

        interests = profile.interests.isEmpty
            ? nil
            : profile.interests

        intents = profile.intents

        availability = profile.availability
        eventPresence = profile.eventPresence

        let goals = NetworkingSelectionPolicy.normalizeGoals(
            profile.networkingGoals
        )

        let offerings = NetworkingSelectionPolicy.normalizeOfferings(
            profile.networkingOfferings
        )

        networkingGoals = goals.isEmpty
            ? nil
            : goals

        networkingOfferings = offerings.isEmpty
            ? nil
            : offerings
    }

    // MARK: - Conversion

    func makeProfile() -> UserProfile {

        UserProfile(
            id: id,
            name: name,
            profession: profession ?? "",
            bio: bio ?? "",
            interests: interests ?? [],
            intents: intents,
            networkingGoals:
                NetworkingSelectionPolicy.normalizeGoals(
                    networkingGoals ?? []
                ),
            networkingOfferings:
                NetworkingSelectionPolicy.normalizeOfferings(
                    networkingOfferings ?? []
                ),
            availability: availability,
            eventPresence: eventPresence
        )
    }
}
