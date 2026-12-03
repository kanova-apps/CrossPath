//
//  DiscoveryFilterService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct DiscoveryFilterService {

    private let matchingService: MatchingService

    init(
        matchingService: MatchingService = .init()
    ) {
        self.matchingService = matchingService
    }

    // MARK: - Apply Filters

    func apply(
        _ filter: DiscoveryFilter,
        to users: [NearbyUser],
        currentProfile: UserProfile
    ) -> [NearbyUser] {

        let filteredUsers = users.filter { user in

            matchesIntent(
                user,
                filter: filter
            )
            &&
            matchesAvailability(
                user,
                filter: filter
            )
            &&
            matchesScore(
                user,
                filter: filter
            )
            &&
            matchesProximity(
                user,
                filter: filter
            )
            &&
            matchesSharedInterests(
                user,
                currentProfile: currentProfile,
                filter: filter
            )
        }

        return sort(
            filteredUsers,
            by: filter.sortOption
        )
    }

    // MARK: - Connection Intent

    private func matchesIntent(
        _ user: NearbyUser,
        filter: DiscoveryFilter
    ) -> Bool {

        guard let intent = filter.intent else {
            return true
        }

        return user.profile.intents.contains(intent)
    }

    // MARK: - Availability

    private func matchesAvailability(
        _ user: NearbyUser,
        filter: DiscoveryFilter
    ) -> Bool {

        guard let availability = filter.availability else {
            return true
        }

        return user.profile.currentAvailability
            .effectiveStatus == availability
    }

    // MARK: - Match Score

    private func matchesScore(
        _ user: NearbyUser,
        filter: DiscoveryFilter
    ) -> Bool {

        user.matchScore >= filter.minimumMatchScore
    }

    // MARK: - Proximity

    private func matchesProximity(
        _ user: NearbyUser,
        filter: DiscoveryFilter
    ) -> Bool {

        guard let proximity = filter.proximity else {
            return true
        }

        return user.discoverySource == .bluetooth && user.proximity == proximity
    }

    // MARK: - Shared Interests

    private func matchesSharedInterests(
        _ user: NearbyUser,
        currentProfile: UserProfile,
        filter: DiscoveryFilter
    ) -> Bool {

        guard filter.sharedInterestsOnly else {
            return true
        }

        return !matchingService.commonInterests(
            currentProfile,
            user.profile
        ).isEmpty
    }

    // MARK: - Sorting

    private func sort(
        _ users: [NearbyUser],
        by option: DiscoverySortOption
    ) -> [NearbyUser] {

        users.sorted { first, second in

            switch option {

            case .highestMatch:

                if first.matchScore != second.matchScore {
                    return first.matchScore > second.matchScore
                }

                if first.rssi != second.rssi {
                    return first.rssi > second.rssi
                }

            case .closestFirst:

                if first.rssi != second.rssi {
                    return first.rssi > second.rssi
                }

                if first.matchScore != second.matchScore {
                    return first.matchScore > second.matchScore
                }

            case .recentlyDetected:

                if first.lastSeen != second.lastSeen {
                    return first.lastSeen > second.lastSeen
                }

            case .alphabetical:

                let comparison = first.profile.name
                    .localizedCaseInsensitiveCompare(
                        second.profile.name
                    )

                if comparison != .orderedSame {
                    return comparison == .orderedAscending
                }
            }

            // Deterministic fallback

            return first.profile.id.uuidString < second.profile.id.uuidString
        }
    }
}
