//
//  BlockedProfileService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation
import Combine

@MainActor
final class BlockedProfileService: ObservableObject {

    // MARK: - Published Properties

    @Published private(set)
    var blockedProfiles: [BlockedProfile] = []

    // MARK: - Private Properties

    private let store: BlockedProfileStore

    private var blockedIDs: Set<UUID> = []

    // MARK: - Initialization

    init(store: BlockedProfileStore? = nil) {

        self.store = store ?? BlockedProfileStore()

        blockedProfiles = self.store.load()
            .sorted {
                $0.blockedAt > $1.blockedAt
            }

        updateBlockedIDs()
    }

    // MARK: - Query

    func isBlocked(_ id: UUID) -> Bool {

        blockedIDs.contains(id)
    }

    // MARK: - Block

    @discardableResult
    func block(_ profile: UserProfile) -> Bool {

        guard !isBlocked(profile.id) else {
            return true
        }

        var updated = blockedProfiles

        updated.insert(
            BlockedProfile(profile: profile),
            at: 0
        )

        guard store.save(updated) else {
            return false
        }

        blockedIDs.insert(profile.id)

        blockedProfiles = updated

        return true
    }

    // MARK: - Unblock

    @discardableResult
    func unblock(_ id: UUID) -> Bool {

        guard isBlocked(id) else {
            return true
        }

        let updated = blockedProfiles.filter {
            $0.id != id
        }

        guard store.save(updated) else {
            return false
        }

        blockedIDs.remove(id)

        blockedProfiles = updated

        return true
    }

    // MARK: - Filtering

    func filter(
        _ users: [NearbyUser]
    ) -> [NearbyUser] {

        users.filter {
            !isBlocked($0.profile.id)
        }
    }

    // MARK: - Helpers

    private func updateBlockedIDs() {

        blockedIDs = Set(
            blockedProfiles.map(\.id)
        )
    }
}
