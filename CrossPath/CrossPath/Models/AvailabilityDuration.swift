//
//  AvailabilityDuration.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated enum AvailabilityDuration: Int,
    CaseIterable,
    Identifiable,
    Sendable {

    case thirtyMinutes = 30
    case oneHour = 60
    case twoHours = 120
    case fourHours = 240
    case indefinite = 0

    var id: Int {
        rawValue
    }

    var title: String {
        switch self {
        case .thirtyMinutes: "30 minutes"
        case .oneHour: "1 hour"
        case .twoHours: "2 hours"
        case .fourHours: "4 hours"
        case .indefinite: "Until manually changed"
        }
    }

    var expirationDate: Date? {
        guard self != .indefinite else {
            return nil
        }

        return Date().addingTimeInterval(
            TimeInterval(rawValue * 60)
        )
    }
}

