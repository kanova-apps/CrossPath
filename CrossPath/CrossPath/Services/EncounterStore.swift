//
//  EncounterStore.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

@MainActor
final class EncounterStore {

    // MARK: - Properties

    private let defaults: UserDefaults

    private let key = "crosspath.encounters"

    // MARK: - Initialization

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // MARK: - Save

    @discardableResult
    func save(_ encounters: [Encounter]) -> Bool {

        do {

            let data = try JSONEncoder()
                .encode(encounters)

            defaults.set(data, forKey: key)

            return true

        } catch {

            print("Failed to save encounters: \(error)")

            return false
        }
    }

    // MARK: - Load

    func load() -> [Encounter] {
        guard let data = defaults.data(forKey: key) else {
            return []
        }

        do {
            return try JSONDecoder().decode(
                [Encounter].self,
                from: data
            )

        } catch {
            print("Failed to load encounters: \(error)")
            return []
        }
    }

    // MARK: - Clear

    func clear() {
        defaults.removeObject(forKey: key)
    }
}
