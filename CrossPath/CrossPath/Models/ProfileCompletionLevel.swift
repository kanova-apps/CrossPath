//
//  ProfileCompletionLevel.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated enum ProfileCompletionLevel: String,
    Sendable {

    case gettingStarted
    case gettingThere
    case good
    case excellent
    case complete

    init(score: Int) {
        switch score {
        case 100:
            self = .complete

        case 80..<100:
            self = .excellent

        case 60..<80:
            self = .good

        case 30..<60:
            self = .gettingThere

        default:
            self = .gettingStarted
        }
    }

    var title: String {
        switch self {
        case .gettingStarted: "Getting started"
        case .gettingThere: "Getting there"
        case .good: "Good"
        case .excellent: "Excellent"
        case .complete: "Complete"
        }
    }

    var message: String {
        switch self {
        case .gettingStarted:
            "Add more information to get started."

        case .gettingThere:
            "Your profile is taking shape."

        case .good:
            "Add a few more details to improve your matches."

        case .excellent:
            "You're almost there!"

        case .complete:
            "Your profile is ready for discovery."
        }
    }

    var icon: String {
        switch self {
        case .gettingStarted:
            "person.crop.circle"

        case .gettingThere:
            "chart.line.uptrend.xyaxis"

        case .good:
            "hand.thumbsup.fill"

        case .excellent:
            "star.fill"

        case .complete:
            "checkmark.seal.fill"
        }
    }
}
