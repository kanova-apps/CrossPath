//
//  ProfileCompletionItem.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated enum ProfileCompletionItem: String,
    CaseIterable,
    Identifiable,
    Sendable {

    case name
    case profession
    case biography
    case interests
    case connectionIntents
    case availability

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .name: "Display name"
        case .profession: "Profession"
        case .biography: "Biography"
        case .interests: "Interests"
        case .connectionIntents: "Connection goals"
        case .availability: "Availability"
        }
    }

    var suggestion: String {
        switch self {
        case .name:
            "Add your display name"

        case .profession:
            "Add your profession"

        case .biography:
            "Write at least 30 characters about yourself"

        case .interests:
            "Add at least 3 unique interests"

        case .connectionIntents:
            "Select at least one connection goal"

        case .availability:
            "Configure your availability status"
        }
    }

    var icon: String {
        switch self {
        case .name:
            "person.crop.circle"

        case .profession:
            "briefcase"

        case .biography:
            "text.alignleft"

        case .interests:
            "star"

        case .connectionIntents:
            "person.2"

        case .availability:
            "clock"
        }
    }

    var weight: Int {
        switch self {
        case .name: 20
        case .profession: 20
        case .biography: 20
        case .interests: 25
        case .connectionIntents: 10
        case .availability: 5
        }
    }
}
