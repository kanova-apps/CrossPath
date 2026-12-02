//
//  ProfessionalRoleService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct ProfessionalRoleService: Sendable {

    // MARK: - Role Definition

    private struct RoleDefinition: Sendable {

        let role: ProfessionalRole

        let keywords: [String]
    }

    // MARK: - Role Definitions

    private static let definitions: [RoleDefinition] = [

        .init(
            role: .founder,
            keywords: [
                "founder",
                "co founder",
                "cofounder",
                "entrepreneur",
                "startup founder"
            ]
        ),

        .init(
            role: .investor,
            keywords: [
                "investor",
                "venture capitalist",
                "angel investor",
                "venture capital"
            ]
        ),

        .init(
            role: .dataScientist,
            keywords: [
                "data scientist",
                "data analyst",
                "machine learning engineer",
                "ml engineer",
                "ai engineer"
            ]
        ),

        .init(
            role: .productManager,
            keywords: [
                "product manager",
                "product owner",
                "product lead"
            ]
        ),

        .init(
            role: .designer,
            keywords: [
                "designer",
                "ui designer",
                "ux designer",
                "graphic designer",
                "product designer",
                "ui ux"
            ]
        ),

        .init(
            role: .engineer,
            keywords: [
                "engineer",
                "developer",
                "programmer",
                "software architect",
                "software development"
            ]
        ),

        .init(
            role: .marketer,
            keywords: [
                "marketer",
                "marketing",
                "growth marketing",
                "digital marketing",
                "brand strategist"
            ]
        ),

        .init(
            role: .researcher,
            keywords: [
                "researcher",
                "research scientist",
                "research associate",
                "scientist"
            ]
        ),

        .init(
            role: .educator,
            keywords: [
                "teacher",
                "educator",
                "professor",
                "instructor",
                "lecturer"
            ]
        ),

        .init(
            role: .mentor,
            keywords: [
                "mentor",
                "career coach",
                "business coach"
            ]
        ),

        .init(
            role: .student,
            keywords: [
                "student",
                "graduate student",
                "undergraduate",
                "phd student"
            ]
        ),

        .init(
            role: .photographer,
            keywords: [
                "photographer",
                "videographer",
                "cinematographer"
            ]
        )
    ]

    // MARK: - Classification

    func classify(
        _ profile: UserProfile
    ) -> ProfessionalRole {

        classify(profile.profession)
    }

    func classify(
        _ profession: String
    ) -> ProfessionalRole {

        let normalized = normalize(profession)

        guard !normalized.isEmpty else {
            return .unknown
        }

        let searchableText = " \(normalized) "

        var bestRole: ProfessionalRole = .unknown

        var bestScore = 0

        for definition in Self.definitions {

            for keyword in definition.keywords {

                let normalizedKeyword = normalize(keyword)

                guard searchableText.contains(
                    " \(normalizedKeyword) "
                ) else {
                    continue
                }

                let score = normalizedKeyword.count

                if score > bestScore {

                    bestScore = score

                    bestRole = definition.role
                }
            }
        }

        return bestRole
    }

    // MARK: - Normalization

    private func normalize(
        _ text: String
    ) -> String {

        text
            .folding(
                options: [
                    .caseInsensitive,
                    .diacriticInsensitive
                ],
                locale: Locale(identifier: "en_US_POSIX")
            )
            .lowercased()
            .components(
                separatedBy: CharacterSet.alphanumerics.inverted
            )
            .filter {
                !$0.isEmpty
            }
            .joined(separator: " ")
    }
}
