//
//  OpportunityType.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated enum OpportunityType:
    String,
    Codable,
    CaseIterable,
    Identifiable,
    Sendable {

    // MARK: - Existing Types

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

    // MARK: - Goal-Based Types

    case careerOpportunity
    case talentRecruitment
    case businessPartnership
    case communityConnection
    case friendship
    case travelCompanionship
    case sportsActivity

    // MARK: - Identity

    var id: String {

        rawValue
    }

    // MARK: - Title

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

        case .careerOpportunity:
            return "Career Opportunity"

        case .talentRecruitment:
            return "Talent Recruitment"

        case .businessPartnership:
            return "Business Partnership"

        case .communityConnection:
            return "Community Connection"

        case .friendship:
            return "Friendship"

        case .travelCompanionship:
            return "Travel Companionship"

        case .sportsActivity:
            return "Sports & Activities"
        }
    }

    // MARK: - Icon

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

        case .careerOpportunity:
            return "briefcase.fill"

        case .talentRecruitment:
            return "person.crop.circle.badge.checkmark"

        case .businessPartnership:
            return "building.2.fill"

        case .communityConnection:
            return "person.3.fill"

        case .friendship:
            return "heart.fill"

        case .travelCompanionship:
            return "airplane"

        case .sportsActivity:
            return "sportscourt.fill"
        }
    }

    // MARK: - Subtitle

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

        case .careerOpportunity:
            return "Explore potential career opportunities."

        case .talentRecruitment:
            return "Connect with potential professional talent."

        case .businessPartnership:
            return "Explore potential business partnerships."

        case .communityConnection:
            return "Build meaningful community connections."

        case .friendship:
            return "Meet people and build new friendships."

        case .travelCompanionship:
            return "Connect over shared travel interests."

        case .sportsActivity:
            return "Find people interested in sports and activities."
        }
    }
}
