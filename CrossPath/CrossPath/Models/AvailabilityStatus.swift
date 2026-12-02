//
//  AvailabilityStatus.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated enum AvailabilityStatus: String,
    Codable,
    CaseIterable,
    Identifiable,
    Sendable {

    case available
    case busy
    case networking
    case socializing

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .available: "Available"
        case .busy: "Busy"
        case .networking: "Networking"
        case .socializing: "Socializing"
        }
    }

    var subtitle: String {
        switch self {
        case .available:
            "Open to meeting new people"

        case .busy:
            "Not available to meet right now"

        case .networking:
            "Looking for professional connections"

        case .socializing:
            "Open to casual conversations"
        }
    }

    var icon: String {
        switch self {
        case .available:
            "person.fill.checkmark"

        case .busy:
            "clock.fill"

        case .networking:
            "person.2.fill"

        case .socializing:
            "bubble.left.and.bubble.right.fill"
        }
    }
}
