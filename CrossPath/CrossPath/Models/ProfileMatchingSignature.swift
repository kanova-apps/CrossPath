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

    init(profile: UserProfile) {

        self.profileID = profile.id

        self.profession = profile.profession

        self.biography = profile.bio

        self.interests = profile.interests

        self.intents = profile.intents
    }
}
