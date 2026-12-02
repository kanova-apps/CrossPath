//
//  BlockedProfile.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct BlockedProfile:
    Identifiable,
    Codable,
    Equatable,
    Sendable {

    let id: UUID

    let name: String

    let blockedAt: Date

    init(
        profile: UserProfile,
        blockedAt: Date = .now
    ) {
        self.id = profile.id
        self.name = profile.name
        self.blockedAt = blockedAt
    }

    var initials: String {

        name
            .split(separator: " ")
            .prefix(2)
            .compactMap(\.first)
            .map(String.init)
            .joined()
            .uppercased()
    }
}
