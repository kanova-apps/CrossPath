//
//  DiscoveryDuration.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated enum DiscoveryDuration: Int,
    Codable,
    CaseIterable,
    Identifiable,
    Sendable {

    case fifteenMinutes = 15
    case thirtyMinutes = 30
    case oneHour = 60
    case twoHours = 120
    case unlimited = 0

    var id: Int {
        rawValue
    }

    var title: String {
        switch self {
        case .fifteenMinutes: "15 minutes"
        case .thirtyMinutes: "30 minutes"
        case .oneHour: "1 hour"
        case .twoHours: "2 hours"
        case .unlimited: "Unlimited"
        }
    }

    var shortTitle: String {
        switch self {
        case .fifteenMinutes: "15m"
        case .thirtyMinutes: "30m"
        case .oneHour: "1h"
        case .twoHours: "2h"
        case .unlimited: "∞"
        }
    }

    var timeInterval: TimeInterval? {
        guard self != .unlimited else {
            return nil
        }

        return TimeInterval(rawValue * 60)
    }

    var isUnlimited: Bool {
        self == .unlimited
    }
}
