//
//  MatchingRequestSignature.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct MatchingRequestSignature:
    Equatable,
    Sendable {

    let currentProfile: ProfileMatchingSignature

    let nearbyProfiles: [ProfileMatchingSignature]

    init(
        currentUser: UserProfile,
        nearbyUsers: [UserProfile]
    ) {

        currentProfile = ProfileMatchingSignature(
            profile: currentUser
        )

        var seenIDs: Set<UUID> = []

        nearbyProfiles = nearbyUsers
            .filter {

                $0.id != currentUser.id &&
                seenIDs.insert($0.id).inserted
            }
            .map {

                ProfileMatchingSignature(profile: $0)
            }
            .sorted {

                $0.profileID.uuidString <
                $1.profileID.uuidString
            }
    }
}
