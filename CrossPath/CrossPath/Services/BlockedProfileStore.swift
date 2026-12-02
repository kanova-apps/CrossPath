//
//  BlockedProfileStore.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

@MainActor
final class BlockedProfileStore {

    // MARK: - Properties

    private let defaults: UserDefaults

    private let key = "crosspath.blockedProfiles"

    // MARK: - Initialization

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // MARK: - Save

    @discardableResult
    func save(_ profiles: [BlockedProfile]) -> Bool {

        do {

            let data = try JSONEncoder()
                .encode(profiles)

            defaults.set(data, forKey: key)

            return true

        } catch {

            print("Failed to save blocked profiles: \(error)")

            return false
        }
    }

    // MARK: - Load

    func load() -> [BlockedProfile] {

        guard let data = defaults.data(forKey: key) else {
            return []
        }

        do {

            return try JSONDecoder().decode(
                [BlockedProfile].self,
                from: data
            )

        } catch {

            print("Failed to load blocked profiles: \(error)")

            return []
        }
    }
}
