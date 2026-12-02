//
//  ComplementaryMatchResult.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct ComplementaryMatchResult:
    Equatable,
    Sendable {

    let currentUserRole: ProfessionalRole

    let nearbyUserRole: ProfessionalRole

    let score: Double

    let opportunities: [String]

    let opportunityTypes: [OpportunityType]

    init(
        currentUserRole: ProfessionalRole,
        nearbyUserRole: ProfessionalRole,
        score: Double,
        opportunities: [String],
        opportunityTypes: [OpportunityType] = []
    ) {

        self.currentUserRole = currentUserRole

        self.nearbyUserRole = nearbyUserRole

        self.score = score

        self.opportunities = opportunities

        self.opportunityTypes = opportunityTypes
    }

    var percentage: Int {

        Int((score * 100).rounded())
    }

    var hasOpportunity: Bool {

        !opportunities.isEmpty && score > 0
    }

    static let zero = ComplementaryMatchResult(
        currentUserRole: .unknown,
        nearbyUserRole: .unknown,
        score: 0,
        opportunities: []
    )
}
