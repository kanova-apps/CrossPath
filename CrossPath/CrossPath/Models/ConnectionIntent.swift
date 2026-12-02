//
//  ConnectionIntent.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated enum ConnectionIntent: String, Codable, CaseIterable, Identifiable, Sendable {

    case professional
    case friendship
    case startup
    case travel
    case sports
    case study
    case community

    var id: String { rawValue }

    var title: String {
        rawValue.capitalized
    }

    var icon: String {
        switch self {
        case .professional: "briefcase"
        case .friendship: "person.2"
        case .startup: "lightbulb"
        case .travel: "airplane"
        case .sports: "figure.run"
        case .study: "book"
        case .community: "person.3"
        }
    }
}
