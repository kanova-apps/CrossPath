//
//  DiscoverySortOption.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated enum DiscoverySortOption: String,
    CaseIterable,
    Identifiable,
    Sendable {

    case highestMatch
    case closestFirst
    case recentlyDetected
    case alphabetical

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .highestMatch:
            "Highest compatibility"

        case .closestFirst:
            "Closest first"

        case .recentlyDetected:
            "Recently detected"

        case .alphabetical:
            "Name (A–Z)"
        }
    }

    var icon: String {
        switch self {
        case .highestMatch:
            "sparkles"

        case .closestFirst:
            "location.circle"

        case .recentlyDetected:
            "clock"

        case .alphabetical:
            "textformat.abc"
        }
    }
}
