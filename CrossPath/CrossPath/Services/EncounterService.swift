//
//  EncounterService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation
import Combine

@MainActor
final class EncounterService: ObservableObject {

    // MARK: - Configuration

    private enum Configuration {

        static let encounterInterval: TimeInterval =
            30 * 60

        static let retentionDays = 30

        static let maximumEncounters = 500

        static let persistenceInterval: TimeInterval = 15
    }

    // MARK: - Published Properties

    @Published private(set) var encounters: [Encounter] = []

    // MARK: - Private Properties

    private let store: EncounterStore

    private var lastSavedAt: Date = .distantPast

    private var hasPendingChanges = false

    // MARK: - Initialization

    init(store: EncounterStore? = nil) {
        self.store = store ?? EncounterStore()

        encounters = self.store.load()

        removeExpiredEncounters()
    }

    // MARK: - Record

    func record(_ users: [NearbyUser]) {

        guard !users.isEmpty else {
            return
        }

        var updatedEncounters = encounters

        for user in users {

            let date = user.lastSeen

            if let index = updatedEncounters.firstIndex(
                where: { $0.id == user.profile.id }
            ) {

                let previousDate =
                    updatedEncounters[index].lastEncounterAt

                guard date >= previousDate else {
                    continue
                }

                let interval = date.timeIntervalSince(
                    previousDate
                )

                let isNewEncounter =
                    interval >= Configuration.encounterInterval

                updatedEncounters[index].update(
                    with: user,
                    date: date,
                    isNewEncounter: isNewEncounter
                )

            } else {

                updatedEncounters.append(
                    Encounter(
                        user: user,
                        date: date
                    )
                )
            }
        }

        updatedEncounters = Array(
            updatedEncounters
                .filter { !isExpired($0) }
                .sorted {
                    $0.lastEncounterAt > $1.lastEncounterAt
                }
                .prefix(Configuration.maximumEncounters)
        )

        guard updatedEncounters != encounters else {
            return
        }

        encounters = updatedEncounters

        hasPendingChanges = true

        persistIfNeeded()
    }

    // MARK: - Remove

    func remove(_ encounter: Encounter) {

        remove(profileID: encounter.id)
    }

    // MARK: - Clear

    func clear() {
        encounters = []

        hasPendingChanges = false

        store.clear()

        lastSavedAt = .now
    }

    // MARK: - Retention

    func removeExpiredEncounters() {

        let retainedEncounters = encounters
            .filter { !isExpired($0) }
            .sorted {
                $0.lastEncounterAt > $1.lastEncounterAt
            }

        let updatedEncounters = Array(
            retainedEncounters.prefix(
                Configuration.maximumEncounters
            )
        )

        guard updatedEncounters != encounters else {
            return
        }

        encounters = updatedEncounters

        hasPendingChanges = true

        flush()
    }

    private func isExpired(
        _ encounter: Encounter
    ) -> Bool {

        guard let cutoff = Calendar.current.date(
            byAdding: .day,
            value: -Configuration.retentionDays,
            to: .now
        ) else {
            return false
        }

        return encounter.lastEncounterAt < cutoff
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

        guard store.save(encounters) else {
            return
        }

        lastSavedAt = .now

        hasPendingChanges = false
    }
    
    // MARK: - Remove by Profile ID

    func remove(profileID: UUID) {

        guard encounters.contains(
            where: { $0.id == profileID }
        ) else {
            return
        }

        encounters.removeAll {
            $0.id == profileID
        }

        hasPendingChanges = true

        flush()
    }
}
