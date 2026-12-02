//
//  MatchLevel.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated enum MatchLevel: String, Codable, Sendable {

    case excellent
    case strong
    case good
    case moderate
    case low

    init(score: Int) {
        switch score {
        case 90...100:
            self = .excellent

        case 75..<90:
            self = .strong

        case 60..<75:
            self = .good

        case 40..<60:
            self = .moderate

        default:
            self = .low
        }
    }

    var title: String {
        switch self {
        case .excellent:
            return "Excellent Match"

        case .strong:
            return "Strong Match"

        case .good:
            return "Good Match"

        case .moderate:
            return "Moderate Match"

        case .low:
            return "Low Match"
        }
    }

    var icon: String {
        switch self {
        case .excellent:
            return "sparkles"

        case .strong:
            return "star.fill"

        case .good:
            return "hand.thumbsup.fill"

        case .moderate:
            return "person.2.fill"

        case .low:
            return "person.fill"
        }
    }
}
