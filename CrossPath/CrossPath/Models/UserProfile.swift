//
//  UserProfile.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct UserProfile:
    Identifiable,
    Codable,
    Equatable,
    Sendable {

    // MARK: - Identity

    var id: UUID = UUID()

    // MARK: - Basic Information

    var name: String = ""

    var profession: String = ""

    var bio: String = ""

    // MARK: - Networking

    var interests: [String] = []

    var intents: [ConnectionIntent] = [.professional]

    var networkingGoals: [NetworkingGoal] = []

    var networkingOfferings: [NetworkingOffering] = []

    // MARK: - Availability

    var availability: UserAvailability? = nil

    // Transient discovery metadata; intentionally excluded from persisted Codable profile.
    var eventPresence: EventPresence? = nil

    // MARK: - Computed Properties

    var initials: String {

        name
            .split(separator: " ")
            .prefix(2)
            .compactMap(\.first)
            .map(String.init)
            .joined()
            .uppercased()
    }

    var isValid: Bool {

        !name
            .trimmingCharacters(
                in: .whitespacesAndNewlines
            )
            .isEmpty
    }

    var currentAvailability: UserAvailability {

        availability ?? UserAvailability(
            status: .busy
        )
    }

    // MARK: - Networking Properties

    var hasNetworkingGoals: Bool {

        !networkingGoals.isEmpty
    }

    var hasNetworkingOfferings: Bool {

        !networkingOfferings.isEmpty
    }

    var hasNetworkingPreferences: Bool {

        hasNetworkingGoals ||
        hasNetworkingOfferings
    }
}

// MARK: - Codable

nonisolated extension UserProfile {

    private enum CodingKeys: String, CodingKey {

        case id
        case name
        case profession
        case bio
        case interests
        case intents
        case availability

        case networkingGoals
        case networkingOfferings
    }

    init(from decoder: Decoder) throws {

        let container = try decoder.container(
            keyedBy: CodingKeys.self
        )

        // MARK: Existing Properties

        id = try container.decode(
            UUID.self,
            forKey: .id
        )

        name = try container.decode(
            String.self,
            forKey: .name
        )

        profession = try container.decode(
            String.self,
            forKey: .profession
        )

        bio = try container.decode(
            String.self,
            forKey: .bio
        )

        interests = try container.decode(
            [String].self,
            forKey: .interests
        )

        intents = try container.decode(
            [ConnectionIntent].self,
            forKey: .intents
        )

        availability = try container.decodeIfPresent(
            UserAvailability.self,
            forKey: .availability
        )

        // MARK: Networking Goals

        let goalValues = try container.decodeIfPresent(
            [String].self,
            forKey: .networkingGoals
        ) ?? []

        networkingGoals =
            NetworkingSelectionPolicy.normalizeGoals(
                goalValues.compactMap {
                    NetworkingGoal(rawValue: $0)
                }
            )

        // MARK: Networking Offerings

        let offeringValues = try container.decodeIfPresent(
            [String].self,
            forKey: .networkingOfferings
        ) ?? []

        networkingOfferings =
            NetworkingSelectionPolicy.normalizeOfferings(
                offeringValues.compactMap {
                    NetworkingOffering(rawValue: $0)
                }
            )
    }

    func encode(to encoder: Encoder) throws {

        var container = encoder.container(
            keyedBy: CodingKeys.self
        )

        try container.encode(id, forKey: .id)

        try container.encode(name, forKey: .name)

        try container.encode(
            profession,
            forKey: .profession
        )

        try container.encode(bio, forKey: .bio)

        try container.encode(
            interests,
            forKey: .interests
        )

        try container.encode(
            intents,
            forKey: .intents
        )

        try container.encodeIfPresent(
            availability,
            forKey: .availability
        )

        let goals =
            NetworkingSelectionPolicy.normalizeGoals(
                networkingGoals
            )

        let offerings =
            NetworkingSelectionPolicy.normalizeOfferings(
                networkingOfferings
            )

        // Omit empty arrays to reduce Bluetooth payload.

        if !goals.isEmpty {

            try container.encode(
                goals.map(\.rawValue),
                forKey: .networkingGoals
            )
        }

        if !offerings.isEmpty {

            try container.encode(
                offerings.map(\.rawValue),
                forKey: .networkingOfferings
            )
        }
    }
}
