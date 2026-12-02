//
//  NetworkingOffering.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated enum NetworkingOffering:
    String,
    Codable,
    CaseIterable,
    Identifiable,
    Sendable {

    // MARK: - Career

    case jobOpportunities = "jobs"
    case professionalTalent = "talent"
    case careerGuidance = "career"
    case professionalNetworking = "network"

    // MARK: - Startup

    case cofounding = "cofound"
    case technicalCofounding = "techco"
    case investment = "invest"
    case startupOpportunities = "startup"
    case businessPartnership = "partner"

    // MARK: - Collaboration

    case projectCollaboration = "project"
    case technicalExpertise = "tech"
    case designExpertise = "design"
    case marketingExpertise = "market"
    case researchCollaboration = "research"

    // MARK: - Learning

    case mentorship = "mentor"
    case willingnessToLearn = "learn"
    case studyCollaboration = "study"
    case skillTraining = "skill"

    // MARK: - Community

    case communitySupport = "community"
    case volunteerOpportunities = "volunteer"

    // MARK: - Personal

    case friendship = "friend"
    case travelCompanionship = "travel"
    case sportsCompanionship = "sports"

    // MARK: - Identity

    var id: String {
        rawValue
    }
}

// MARK: - Category

nonisolated extension NetworkingOffering {

    var category: NetworkingGoalCategory {

        switch self {

        case .jobOpportunities,
             .professionalTalent,
             .careerGuidance,
             .professionalNetworking:

            return .career

        case .cofounding,
             .technicalCofounding,
             .investment,
             .startupOpportunities,
             .businessPartnership:

            return .startup

        case .projectCollaboration,
             .technicalExpertise,
             .designExpertise,
             .marketingExpertise,
             .researchCollaboration:

            return .collaboration

        case .mentorship,
             .willingnessToLearn,
             .studyCollaboration,
             .skillTraining:

            return .learning

        case .communitySupport,
             .volunteerOpportunities:

            return .community

        case .friendship,
             .travelCompanionship,
             .sportsCompanionship:

            return .personal
        }
    }
}

// MARK: - Display Title

nonisolated extension NetworkingOffering {

    var title: String {

        switch self {

        case .jobOpportunities:
            return "Job Opportunities"

        case .professionalTalent:
            return "Professional Talent"

        case .careerGuidance:
            return "Career Guidance"

        case .professionalNetworking:
            return "Professional Networking"

        case .cofounding:
            return "Co-founding"

        case .technicalCofounding:
            return "Technical Co-founding"

        case .investment:
            return "Investment"

        case .startupOpportunities:
            return "Startup Opportunities"

        case .businessPartnership:
            return "Business Partnership"

        case .projectCollaboration:
            return "Project Collaboration"

        case .technicalExpertise:
            return "Technical Expertise"

        case .designExpertise:
            return "Design Expertise"

        case .marketingExpertise:
            return "Marketing Expertise"

        case .researchCollaboration:
            return "Research Collaboration"

        case .mentorship:
            return "Mentorship"

        case .willingnessToLearn:
            return "Willingness to Learn"

        case .studyCollaboration:
            return "Study Collaboration"

        case .skillTraining:
            return "Skill Training"

        case .communitySupport:
            return "Community Support"

        case .volunteerOpportunities:
            return "Volunteer Opportunities"

        case .friendship:
            return "Friendship"

        case .travelCompanionship:
            return "Travel Companionship"

        case .sportsCompanionship:
            return "Sports Companionship"
        }
    }
}

// MARK: - SF Symbols

nonisolated extension NetworkingOffering {

    var icon: String {

        switch self {

        case .jobOpportunities:
            return "briefcase.fill"

        case .professionalTalent:
            return "person.crop.circle.badge.checkmark"

        case .careerGuidance:
            return "chart.line.uptrend.xyaxis"

        case .professionalNetworking:
            return "person.2.fill"

        case .cofounding:
            return "person.2.circle.fill"

        case .technicalCofounding:
            return "laptopcomputer"

        case .investment:
            return "dollarsign.circle.fill"

        case .startupOpportunities:
            return "lightbulb.fill"

        case .businessPartnership:
            return "building.2.fill"

        case .projectCollaboration:
            return "square.stack.3d.up.fill"

        case .technicalExpertise:
            return "chevron.left.forwardslash.chevron.right"

        case .designExpertise:
            return "paintbrush.fill"

        case .marketingExpertise:
            return "megaphone.fill"

        case .researchCollaboration:
            return "magnifyingglass"

        case .mentorship:
            return "person.fill.checkmark"

        case .willingnessToLearn:
            return "book.fill"

        case .studyCollaboration:
            return "books.vertical.fill"

        case .skillTraining:
            return "graduationcap.fill"

        case .communitySupport:
            return "person.3.fill"

        case .volunteerOpportunities:
            return "hands.sparkles.fill"

        case .friendship:
            return "heart.fill"

        case .travelCompanionship:
            return "airplane"

        case .sportsCompanionship:
            return "sportscourt.fill"
        }
    }
}

// MARK: - Category Retrieval

nonisolated extension NetworkingOffering {

    static func offerings(
        in category: NetworkingGoalCategory
    ) -> [NetworkingOffering] {

        allCases.filter {
            $0.category == category
        }
    }
}
