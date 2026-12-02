//
//  DiscoveryFilter.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct DiscoveryFilter: Equatable, Sendable {

    var intent: ConnectionIntent?

    var availability: AvailabilityStatus?

    var minimumMatchScore: Int = 0

    var proximity: NearbyUser.Proximity?

    var sharedInterestsOnly: Bool = false

    var sortOption: DiscoverySortOption = .highestMatch

    // MARK: - Default

    static let `default` = DiscoveryFilter()

    // MARK: - Active Filters

    var activeFilterCount: Int {
        var count = 0

        if intent != nil {
            count += 1
        }

        if availability != nil {
            count += 1
        }

        if minimumMatchScore > 0 {
            count += 1
        }

        if proximity != nil {
            count += 1
        }

        if sharedInterestsOnly {
            count += 1
        }

        return count
    }

    var isActive: Bool {
        activeFilterCount > 0
    }

    var isModified: Bool {
        self != Self.default
    }

    // MARK: - Reset

    mutating func reset() {
        self = .default
    }
}
