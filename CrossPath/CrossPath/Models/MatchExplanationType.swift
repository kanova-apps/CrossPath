//
//  MatchExplanationType.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated enum MatchExplanationType: String,
    Codable,
    CaseIterable,
    Equatable,
    Sendable {

    case sharedInterests
    case sharedIntents
    case semanticInterests
    case semanticProfession
    case semanticBiography
    case complementaryRoles
    case general

    var title: String {

        switch self {

        case .sharedInterests:
            return "Shared interests"

        case .sharedIntents:
            return "Common connection goals"

        case .semanticInterests:
            return "Related interests"

        case .semanticProfession:
            return "Related professional expertise"

        case .semanticBiography:
            return "Related backgrounds"

        case .complementaryRoles:
            return "Collaboration opportunity"

        case .general:
            return "Explore a new connection"
        }
    }

    var icon: String {

        switch self {

        case .sharedInterests:
            return "heart.fill"

        case .sharedIntents:
            return "target"

        case .semanticInterests:
            return "brain"

        case .semanticProfession:
            return "briefcase.fill"

        case .semanticBiography:
            return "person.text.rectangle"

        case .complementaryRoles:
            return "lightbulb.fill"

        case .general:
            return "person.2.fill"
        }
    }

    var priority: Int {

        switch self {

        case .complementaryRoles:
            return 100

        case .sharedInterests:
            return 90

        case .sharedIntents:
            return 80

        case .semanticInterests:
            return 70

        case .semanticProfession:
            return 60

        case .semanticBiography:
            return 50

        case .general:
            return 0
        }
    }
}
