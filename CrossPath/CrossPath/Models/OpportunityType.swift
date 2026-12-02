//
//  OpportunityType.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated enum OpportunityType: String,
    Codable,
    CaseIterable,
    Identifiable,
    Sendable {

    case startupCollaboration
    case investment
    case productDevelopment
    case technologyCollaboration
    case researchCollaboration
    case mentorship
    case education
    case creativeCollaboration
    case marketingCollaboration
    case professionalNetworking

    var id: String {

        rawValue
    }

    var title: String {

        switch self {

        case .startupCollaboration:
            return "Startup Collaboration"

        case .investment:
            return "Investment Networking"

        case .productDevelopment:
            return "Product Development"

        case .technologyCollaboration:
            return "Technology Collaboration"

        case .researchCollaboration:
            return "Research Collaboration"

        case .mentorship:
            return "Mentorship"

        case .education:
            return "Learning & Education"

        case .creativeCollaboration:
            return "Creative Collaboration"

        case .marketingCollaboration:
            return "Marketing Collaboration"

        case .professionalNetworking:
            return "Professional Networking"
        }
    }

    var icon: String {

        switch self {

        case .startupCollaboration:
            return "rocket.fill"

        case .investment:
            return "chart.line.uptrend.xyaxis"

        case .productDevelopment:
            return "square.stack.3d.up.fill"

        case .technologyCollaboration:
            return "cpu"

        case .researchCollaboration:
            return "magnifyingglass"

        case .mentorship:
            return "person.2.fill"

        case .education:
            return "graduationcap.fill"

        case .creativeCollaboration:
            return "paintpalette.fill"

        case .marketingCollaboration:
            return "megaphone.fill"

        case .professionalNetworking:
            return "briefcase.fill"
        }
    }

    var subtitle: String {

        switch self {

        case .startupCollaboration:
            return "Explore building something together."

        case .investment:
            return "Discuss startup and investment interests."

        case .productDevelopment:
            return "Combine expertise to develop products."

        case .technologyCollaboration:
            return "Explore software and technology projects."

        case .researchCollaboration:
            return "Explore shared research opportunities."

        case .mentorship:
            return "Exchange knowledge and career guidance."

        case .education:
            return "Learn and grow through shared knowledge."

        case .creativeCollaboration:
            return "Collaborate on creative projects."

        case .marketingCollaboration:
            return "Explore branding and growth opportunities."

        case .professionalNetworking:
            return "Expand your professional network."
        }
    }
}
