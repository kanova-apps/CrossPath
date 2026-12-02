//
//  GoalAlignmentType.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated enum GoalAlignmentType:
    String,
    Codable,
    CaseIterable,
    Identifiable,
    Sendable {

    case none

    case outgoing

    case incoming

    case mutual

    var id: String {
        rawValue
    }

    var title: String {

        switch self {

        case .none:
            return "No Goal Alignment"

        case .outgoing:
            return "Matches Your Goals"

        case .incoming:
            return "Matches Their Goals"

        case .mutual:
            return "Mutual Alignment"
        }
    }

    var subtitle: String {

        switch self {

        case .none:
            return "No explicit networking goals align."

        case .outgoing:
            return "They offer something you are looking for."

        case .incoming:
            return "You offer something they are looking for."

        case .mutual:
            return "You both offer something the other needs."
        }
    }

    var icon: String {

        switch self {

        case .none:
            return "minus.circle"

        case .outgoing:
            return "arrow.up.right.circle.fill"

        case .incoming:
            return "arrow.down.left.circle.fill"

        case .mutual:
            return "arrow.left.arrow.right.circle.fill"
        }
    }
}
