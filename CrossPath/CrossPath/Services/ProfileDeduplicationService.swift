//
//  ProfileDeduplicationService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct ProfileDeduplicationService: Sendable {

    // MARK: - Deduplication

    func deduplicate(
        _ users: [NearbyUser]
    ) -> [NearbyUser] {

        var uniqueUsers: [UUID: NearbyUser] = [:]

        for user in users {

            let profileID = user.profile.id

            guard let existingUser = uniqueUsers[profileID] else {

                uniqueUsers[profileID] = user

                continue
            }

            if shouldReplace(
                existingUser,
                with: user
            ) {

                uniqueUsers[profileID] = user
            }
        }

        return Array(uniqueUsers.values)
    }

    // MARK: - Selection

    private func shouldReplace(
        _ existingUser: NearbyUser,
        with candidate: NearbyUser
    ) -> Bool {

        // Prefer the strongest Bluetooth signal.

        if candidate.discoverySource != existingUser.discoverySource {
            // Preserve the Bluetooth peer identifier for existing transport operations.
            if candidate.discoverySource == .bluetooth { return true }
            if existingUser.discoverySource == .bluetooth { return false }
        }

        if candidate.discoverySource == .bluetooth, existingUser.discoverySource == .bluetooth, candidate.rssi != existingUser.rssi {

            return candidate.rssi > existingUser.rssi
        }

        // Prefer the most recently detected user.

        if candidate.lastSeen != existingUser.lastSeen {

            return candidate.lastSeen > existingUser.lastSeen
        }

        // Deterministic fallback.

        return candidate.id.uuidString <
            existingUser.id.uuidString
    }
}
