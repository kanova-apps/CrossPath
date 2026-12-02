//
//  ProfileStore.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

@MainActor
final class ProfileStore {

    private let defaults: UserDefaults

    private let profileKey = "crosspath.user.profile"

    init(defaults: UserDefaults = .standard) {

        self.defaults = defaults
    }

    // MARK: - Save

    @discardableResult
    func save(_ profile: UserProfile) -> Bool {

        do {

            let data = try JSONEncoder().encode(profile)

            defaults.set(data, forKey: profileKey)

            return true

        } catch {

            print("Failed to save profile: \(error)")

            return false
        }
    }

    // MARK: - Load

    func load() -> UserProfile {

        guard let data = defaults.data(forKey: profileKey) else {

            return UserProfile()
        }

        do {

            return try JSONDecoder().decode(
                UserProfile.self,
                from: data
            )

        } catch {

            print("Failed to load profile: \(error)")

            return UserProfile()
        }
    }

    // MARK: - Delete

    func delete() {

        defaults.removeObject(forKey: profileKey)
    }
}
