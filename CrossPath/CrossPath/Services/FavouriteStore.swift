//
//  FavouriteStore.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

@MainActor
final class FavouriteStore {

    // MARK: - Properties

    private let defaults: UserDefaults

    private let key = "crosspath.favourites"

    // MARK: - Initialization

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // MARK: - Save

    @discardableResult
    func save(_ favourites: [FavouriteProfile]) -> Bool {

        do {

            let data = try JSONEncoder()
                .encode(favourites)

            defaults.set(data, forKey: key)

            return true

        } catch {

            print("Failed to save favourites: \(error)")

            return false
        }
    }

    // MARK: - Load

    func load() -> [FavouriteProfile] {

        guard let data = defaults.data(forKey: key) else {
            return []
        }

        do {

            return try JSONDecoder().decode(
                [FavouriteProfile].self,
                from: data
            )

        } catch {

            print("Failed to load favourites: \(error)")

            return []
        }
    }

    // MARK: - Clear

    func clear() {
        defaults.removeObject(forKey: key)
    }
}
