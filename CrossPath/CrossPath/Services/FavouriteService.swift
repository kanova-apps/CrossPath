//
//  FavouriteService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation
import Combine

@MainActor
final class FavouriteService: ObservableObject {

    // MARK: - Configuration

    private enum Configuration {

        static let persistenceInterval: TimeInterval = 15

        static let maximumFavourites = 500
    }

    // MARK: - Published Properties

    @Published private(set)
    var favourites: [FavouriteProfile] = []

    // MARK: - Private Properties

    private let store: FavouriteStore

    private var lastSavedAt: Date = .distantPast

    private var hasPendingChanges = false

    // MARK: - Initialization

    init(store: FavouriteStore? = nil) {

        self.store = store ?? FavouriteStore()

        favourites = self.store.load()
            .sorted {
                $0.savedAt > $1.savedAt
            }
    }

    // MARK: - Query

    func isFavourite(_ id: UUID) -> Bool {

        favourites.contains {
            $0.id == id
        }
    }

    func favourite(for id: UUID) -> FavouriteProfile? {

        favourites.first {
            $0.id == id
        }
    }

    // MARK: - Add

    @discardableResult
    func add(_ favourite: FavouriteProfile) -> Bool {

        guard !isFavourite(favourite.id) else {
            return true
        }

        guard favourites.count <
                Configuration.maximumFavourites else {
            return false
        }

        var updated = favourites

        updated.insert(favourite, at: 0)

        guard store.save(updated) else {
            return false
        }

        favourites = updated

        hasPendingChanges = false

        lastSavedAt = .now

        return true
    }

    // MARK: - Remove

    @discardableResult
    func remove(_ id: UUID) -> Bool {

        let updated = favourites.filter {
            $0.id != id
        }

        guard updated != favourites else {
            return true
        }

        guard store.save(updated) else {
            return false
        }

        favourites = updated

        hasPendingChanges = false

        lastSavedAt = .now

        return true
    }

    // MARK: - Toggle

    @discardableResult
    func toggle(_ favourite: FavouriteProfile) -> Bool {

        if isFavourite(favourite.id) {

            return remove(favourite.id)

        } else {

            return add(favourite)
        }
    }

    // MARK: - Update

    func update(_ users: [NearbyUser]) {

        guard !favourites.isEmpty,
              !users.isEmpty else {
            return
        }

        var updated = favourites

        for user in users {

            guard let index = updated.firstIndex(
                where: { $0.id == user.profile.id }
            ) else {
                continue
            }

            updated[index].update(with: user)
        }

        guard updated != favourites else {
            return
        }

        favourites = updated

        hasPendingChanges = true

        persistIfNeeded()
    }

    // MARK: - Clear

    func clear() {

        store.clear()

        favourites = []

        hasPendingChanges = false

        lastSavedAt = .now
    }

    // MARK: - Persistence

    private func persistIfNeeded() {

        guard Date.now.timeIntervalSince(lastSavedAt)
                >= Configuration.persistenceInterval else {
            return
        }

        flush()
    }

    func flush() {

        guard hasPendingChanges else {
            return
        }

        guard store.save(favourites) else {
            return
        }

        lastSavedAt = .now

        hasPendingChanges = false
    }
}
