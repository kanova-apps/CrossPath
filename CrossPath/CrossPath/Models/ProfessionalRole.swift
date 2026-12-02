//
//  ProfessionalRole.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated enum ProfessionalRole: String,
    Codable,
    CaseIterable,
    Equatable,
    Sendable {

    case engineer
    case designer
    case founder
    case investor
    case productManager
    case marketer
    case researcher
    case dataScientist
    case educator
    case student
    case mentor
    case photographer
    case unknown

    var title: String {

        switch self {

        case .engineer:
            return "Engineer"

        case .designer:
            return "Designer"

        case .founder:
            return "Founder"

        case .investor:
            return "Investor"

        case .productManager:
            return "Product Manager"

        case .marketer:
            return "Marketer"

        case .researcher:
            return "Researcher"

        case .dataScientist:
            return "Data Scientist"

        case .educator:
            return "Educator"

        case .student:
            return "Student"

        case .mentor:
            return "Mentor"

        case .photographer:
            return "Photographer"

        case .unknown:
            return "Unknown"
        }
    }
}
