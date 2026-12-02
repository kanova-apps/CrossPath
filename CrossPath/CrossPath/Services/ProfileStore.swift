//
//  ProfileStore.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

final class ProfileStore {

    private let defaults: UserDefaults

    private let profileKey = "crosspath.user.profile"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func save(_ profile: UserProfile) {

        guard let data = try? JSONEncoder().encode(profile) else {
            return
        }

        defaults.set(data, forKey: profileKey)
    }

    func load() -> UserProfile {

        guard
            let data = defaults.data(forKey: profileKey),
            let profile = try? JSONDecoder().decode(
                UserProfile.self,
                from: data
            )
        else {
            return UserProfile()
        }

        return profile
    }

    func delete() {
        defaults.removeObject(forKey: profileKey)
    }
}
