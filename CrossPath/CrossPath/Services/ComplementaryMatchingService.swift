//
//  ComplementaryMatchingService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct ComplementaryMatchingService: Sendable {

    // MARK: - Rule

    private struct Rule: Sendable {

        let firstRole: ProfessionalRole

        let secondRole: ProfessionalRole

        let score: Double

        let opportunity: String

        let opportunityType: OpportunityType

        func matches(
            _ first: ProfessionalRole,
            _ second: ProfessionalRole
        ) -> Bool {

            (
                firstRole == first &&
                secondRole == second
            ) ||
            (
                firstRole == second &&
                secondRole == first
            )
        }
    }

    // MARK: - Properties

    private let roleService: ProfessionalRoleService

    // MARK: - Initialization

    init(
        roleService: ProfessionalRoleService = .init()
    ) {

        self.roleService = roleService
    }

    // MARK: - Rules

    private static let rules: [Rule] = [

        .init(
            firstRole: .founder,
            secondRole: .engineer,
            score: 0.95,
            opportunity: "Potential startup product collaboration",
            opportunityType: .startupCollaboration
        ),

        .init(
            firstRole: .founder,
            secondRole: .investor,
            score: 0.95,
            opportunity: "Potential startup funding discussion",
            opportunityType: .investment
        ),

        .init(
            firstRole: .engineer,
            secondRole: .designer,
            score: 0.90,
            opportunity: "Potential product design and development collaboration",
            opportunityType: .productDevelopment
        ),

        .init(
            firstRole: .engineer,
            secondRole: .productManager,
            score: 0.90,
            opportunity: "Potential product development collaboration",
            opportunityType: .productDevelopment
        ),

        .init(
            firstRole: .founder,
            secondRole: .designer,
            score: 0.85,
            opportunity: "Potential startup design collaboration",
            opportunityType: .startupCollaboration
        ),

        .init(
            firstRole: .founder,
            secondRole: .marketer,
            score: 0.85,
            opportunity: "Potential startup growth collaboration",
            opportunityType: .marketingCollaboration
        ),

        .init(
            firstRole: .researcher,
            secondRole: .dataScientist,
            score: 0.90,
            opportunity: "Potential data-driven research collaboration",
            opportunityType: .researchCollaboration
        ),

        .init(
            firstRole: .engineer,
            secondRole: .dataScientist,
            score: 0.85,
            opportunity: "Potential AI and software development collaboration",
            opportunityType: .technologyCollaboration
        ),

        .init(
            firstRole: .student,
            secondRole: .mentor,
            score: 0.95,
            opportunity: "Potential career mentorship",
            opportunityType: .mentorship
        ),

        .init(
            firstRole: .student,
            secondRole: .educator,
            score: 0.85,
            opportunity: "Potential educational collaboration",
            opportunityType: .education
        ),

        .init(
            firstRole: .photographer,
            secondRole: .designer,
            score: 0.85,
            opportunity: "Potential creative collaboration",
            opportunityType: .creativeCollaboration
        ),

        .init(
            firstRole: .photographer,
            secondRole: .marketer,
            score: 0.80,
            opportunity: "Potential visual content collaboration",
            opportunityType: .creativeCollaboration
        ),

        .init(
            firstRole: .designer,
            secondRole: .marketer,
            score: 0.80,
            opportunity: "Potential branding collaboration",
            opportunityType: .marketingCollaboration
        ),

        .init(
            firstRole: .founder,
            secondRole: .productManager,
            score: 0.90,
            opportunity: "Potential product strategy collaboration",
            opportunityType: .startupCollaboration
        ),

        .init(
            firstRole: .researcher,
            secondRole: .engineer,
            score: 0.80,
            opportunity: "Potential research and technology collaboration",
            opportunityType: .researchCollaboration
        )
    ]

    // MARK: - Matching

    func match(
        currentUser: UserProfile,
        nearbyUser: UserProfile
    ) -> ComplementaryMatchResult {

        let firstRole = roleService.classify(currentUser)

        let secondRole = roleService.classify(nearbyUser)

        guard firstRole != .unknown,
              secondRole != .unknown,
              firstRole != secondRole else {

            return ComplementaryMatchResult(
                currentUserRole: firstRole,
                nearbyUserRole: secondRole,
                score: 0,
                opportunities: []
            )
        }

        guard hasRelevantIntent(currentUser),
              hasRelevantIntent(nearbyUser) else {

            return ComplementaryMatchResult(
                currentUserRole: firstRole,
                nearbyUserRole: secondRole,
                score: 0,
                opportunities: []
            )
        }

        let matchingRules = Self.rules.filter {

            $0.matches(firstRole, secondRole)
        }

        let score = matchingRules
            .map(\.score)
            .max() ?? 0

        let opportunities = matchingRules
            .map(\.opportunity)

        return ComplementaryMatchResult(
            currentUserRole: firstRole,
            nearbyUserRole: secondRole,
            score: score,
            opportunities: opportunities,
            opportunityTypes: matchingRules.map(\.opportunityType)
        )
    }

    // MARK: - Intent Validation

    private func hasRelevantIntent(
        _ profile: UserProfile
    ) -> Bool {

        profile.intents.contains(.professional) ||
        profile.intents.contains(.startup) ||
        profile.intents.contains(.study)
    }
}
