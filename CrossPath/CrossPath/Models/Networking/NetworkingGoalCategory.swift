//
//  NetworkingGoalCategory.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated enum NetworkingGoalCategory:
    String,
    Codable,
    CaseIterable,
    Identifiable,
    Sendable {

    case career
    case startup
    case collaboration
    case learning
    case community
    case personal

    var id: String {
        rawValue
    }

    var title: String {

        switch self {

        case .career:
            return "Career"

        case .startup:
            return "Startup & Business"

        case .collaboration:
            return "Collaboration"

        case .learning:
            return "Learning & Growth"

        case .community:
            return "Community"

        case .personal:
            return "Personal"
        }
    }

    var icon: String {

        switch self {

        case .career:
            return "briefcase.fill"

        case .startup:
            return "lightbulb.fill"

        case .collaboration:
            return "person.2.fill"

        case .learning:
            return "graduationcap.fill"

        case .community:
            return "person.3.fill"

        case .personal:
            return "heart.fill"
        }
    }
}
