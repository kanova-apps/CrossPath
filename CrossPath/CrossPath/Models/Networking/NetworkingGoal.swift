//
//  NetworkingGoal.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated enum NetworkingGoal:
    String,
    Codable,
    CaseIterable,
    Identifiable,
    Sendable {

    // MARK: - Career

    case jobOpportunity = "job"
    case hiringTalent = "hire"
    case careerAdvice = "career"
    case professionalNetworking = "network"

    // MARK: - Startup

    case cofounder = "cofound"
    case technicalCofounder = "techco"
    case investor = "invest"
    case startupOpportunity = "startup"
    case businessPartner = "partner"

    // MARK: - Collaboration

    case projectCollaborator = "project"
    case technicalExpertise = "tech"
    case designExpertise = "design"
    case marketingExpertise = "market"
    case researchCollaborator = "research"

    // MARK: - Learning

    case mentor = "mentor"
    case mentee = "mentee"
    case studyPartner = "study"
    case skillDevelopment = "skill"

    // MARK: - Community

    case communityConnection = "community"
    case volunteering = "volunteer"

    // MARK: - Personal

    case friendship = "friend"
    case travelCompanion = "travel"
    case sportsPartner = "sports"

    // MARK: - Identity

    var id: String {
        rawValue
    }
}


nonisolated extension NetworkingGoal {

    var category: NetworkingGoalCategory {

        switch self {

        case .jobOpportunity,
             .hiringTalent,
             .careerAdvice,
             .professionalNetworking:

            return .career

        case .cofounder,
             .technicalCofounder,
             .investor,
             .startupOpportunity,
             .businessPartner:

            return .startup

        case .projectCollaborator,
             .technicalExpertise,
             .designExpertise,
             .marketingExpertise,
             .researchCollaborator:

            return .collaboration

        case .mentor,
             .mentee,
             .studyPartner,
             .skillDevelopment:

            return .learning

        case .communityConnection,
             .volunteering:

            return .community

        case .friendship,
             .travelCompanion,
             .sportsPartner:

            return .personal
        }
    }
}

nonisolated extension NetworkingGoal {

    var title: String {

        switch self {

        case .jobOpportunity:
            return "Job Opportunity"

        case .hiringTalent:
            return "Hiring Talent"

        case .careerAdvice:
            return "Career Advice"

        case .professionalNetworking:
            return "Professional Networking"

        case .cofounder:
            return "Co-founder"

        case .technicalCofounder:
            return "Technical Co-founder"

        case .investor:
            return "Investor"

        case .startupOpportunity:
            return "Startup Opportunity"

        case .businessPartner:
            return "Business Partner"

        case .projectCollaborator:
            return "Project Collaborator"

        case .technicalExpertise:
            return "Technical Expertise"

        case .designExpertise:
            return "Design Expertise"

        case .marketingExpertise:
            return "Marketing Expertise"

        case .researchCollaborator:
            return "Research Collaborator"

        case .mentor:
            return "Mentor"

        case .mentee:
            return "Mentee"

        case .studyPartner:
            return "Study Partner"

        case .skillDevelopment:
            return "Skill Development"

        case .communityConnection:
            return "Community Connection"

        case .volunteering:
            return "Volunteering"

        case .friendship:
            return "Friendship"

        case .travelCompanion:
            return "Travel Companion"

        case .sportsPartner:
            return "Sports Partner"
        }
    }
}

nonisolated extension NetworkingGoal {

    var icon: String {

        switch self {

        case .jobOpportunity:
            return "briefcase.fill"

        case .hiringTalent:
            return "person.badge.plus"

        case .careerAdvice:
            return "chart.line.uptrend.xyaxis"

        case .professionalNetworking:
            return "person.2.fill"

        case .cofounder:
            return "person.2.circle.fill"

        case .technicalCofounder:
            return "laptopcomputer"

        case .investor:
            return "dollarsign.circle.fill"

        case .startupOpportunity:
            return "lightbulb.fill"

        case .businessPartner:
            return "building.2.fill"

        case .projectCollaborator:
            return "square.stack.3d.up.fill"

        case .technicalExpertise:
            return "chevron.left.forwardslash.chevron.right"

        case .designExpertise:
            return "paintbrush.fill"

        case .marketingExpertise:
            return "megaphone.fill"

        case .researchCollaborator:
            return "magnifyingglass"

        case .mentor:
            return "person.fill.checkmark"

        case .mentee:
            return "person.fill.questionmark"

        case .studyPartner:
            return "book.fill"

        case .skillDevelopment:
            return "graduationcap.fill"

        case .communityConnection:
            return "person.3.fill"

        case .volunteering:
            return "hands.sparkles.fill"

        case .friendship:
            return "heart.fill"

        case .travelCompanion:
            return "airplane"

        case .sportsPartner:
            return "sportscourt.fill"
        }
    }
}

nonisolated extension NetworkingGoal {

    static func goals(
        in category: NetworkingGoalCategory
    ) -> [NetworkingGoal] {

        allCases.filter {
            $0.category == category
        }
    }
}
