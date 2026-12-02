//
//  OpportunityDiscoveryServiceTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import XCTest
@testable import CrossPath

final class OpportunityDiscoveryServiceTests: XCTestCase {

    private let service = OpportunityDiscoveryService()

    // MARK: - Fixtures

    private func makeResult(
        score: Int = 80,
        complementaryScore: Double = 0.95,
        types: [OpportunityType] = [.startupCollaboration],
        sharedIntents: [ConnectionIntent] = [.professional]
    ) -> HybridMatchResult {

        let ruleBasedResult = MatchResult(
            score: 50,
            interestScore: 0,
            intentScore: sharedIntents.isEmpty ? 0 : 1,
            professionScore: 0,
            biographyScore: 0,
            sharedInterests: [],
            sharedIntents: sharedIntents,
            reasons: []
        )

        let complementaryResult = ComplementaryMatchResult(
            currentUserRole: .engineer,
            nearbyUserRole: .founder,
            score: complementaryScore,
            opportunities: types.map(\.subtitle),
            opportunityTypes: types
        )

        return HybridMatchResult(
            ruleBasedResult: ruleBasedResult,
            semanticResult: .zero,
            complementaryResult: complementaryResult,
            semanticBonus: 0,
            complementaryBonus: 0,
            score: score
        )
    }

    private func makeOpportunity(
        type: OpportunityType = .startupCollaboration,
        matchScore: Int = 80,
        opportunityScore: Int = 95
    ) -> ConnectionOpportunity {

        ConnectionOpportunity(
            profile: UserProfile(name: "Test User"),
            type: type,
            matchScore: matchScore,
            opportunityScore: opportunityScore,
            explanation: type.subtitle,
            conversationStarter: nil
        )
    }

    // MARK: - Discovery

    func testStartupOpportunity() {

        let opportunities = service.discover(
            currentUser: UserProfile(name: "Alex"),
            nearbyUser: UserProfile(name: "Sarah"),
            matchResult: makeResult()
        )

        XCTAssertEqual(opportunities.count, 1)

        XCTAssertEqual(
            opportunities.first?.type,
            .startupCollaboration
        )

        XCTAssertEqual(
            opportunities.first?.opportunityScore,
            95
        )
    }

    func testSelfOpportunityIsExcluded() {

        let profile = UserProfile(name: "Alex")

        let opportunities = service.discover(
            currentUser: profile,
            nearbyUser: profile,
            matchResult: makeResult()
        )

        XCTAssertTrue(opportunities.isEmpty)
    }

    func testMultipleOpportunityTypes() {

        let opportunities = service.discover(
            currentUser: UserProfile(name: "Alex"),
            nearbyUser: UserProfile(name: "Sarah"),
            matchResult: makeResult(
                types: [
                    .startupCollaboration,
                    .productDevelopment
                ]
            )
        )

        XCTAssertEqual(opportunities.count, 2)
    }

    func testDuplicateOpportunityTypesAreRemoved() {

        let opportunities = service.discover(
            currentUser: UserProfile(name: "Alex"),
            nearbyUser: UserProfile(name: "Sarah"),
            matchResult: makeResult(
                types: [
                    .startupCollaboration,
                    .startupCollaboration
                ]
            )
        )

        XCTAssertEqual(opportunities.count, 1)
    }

    func testLowOpportunityScoreIsIgnored() {

        let opportunities = service.discover(
            currentUser: UserProfile(name: "Alex"),
            nearbyUser: UserProfile(name: "Sarah"),
            matchResult: makeResult(
                score: 50,
                complementaryScore: 0.50
            )
        )

        XCTAssertTrue(opportunities.isEmpty)
    }

    func testMinimumOpportunityThreshold() {

        let opportunities = service.discover(
            currentUser: UserProfile(name: "Alex"),
            nearbyUser: UserProfile(name: "Sarah"),
            matchResult: makeResult(
                complementaryScore: 0.75
            )
        )

        XCTAssertEqual(opportunities.count, 1)
    }

    // MARK: - Professional Networking

    func testProfessionalNetworkingFallback() {

        let opportunities = service.discover(
            currentUser: UserProfile(name: "Alex"),
            nearbyUser: UserProfile(name: "Sarah"),
            matchResult: makeResult(
                score: 85,
                complementaryScore: 0,
                types: []
            )
        )

        XCTAssertEqual(opportunities.count, 1)

        XCTAssertEqual(
            opportunities.first?.type,
            .professionalNetworking
        )
    }

    func testNetworkingRequiresSharedProfessionalIntent() {

        let opportunities = service.discover(
            currentUser: UserProfile(name: "Alex"),
            nearbyUser: UserProfile(name: "Sarah"),
            matchResult: makeResult(
                score: 85,
                complementaryScore: 0,
                types: [],
                sharedIntents: [.friendship]
            )
        )

        XCTAssertTrue(opportunities.isEmpty)
    }

    func testNetworkingRequiresMinimumScore() {

        let opportunities = service.discover(
            currentUser: UserProfile(name: "Alex"),
            nearbyUser: UserProfile(name: "Sarah"),
            matchResult: makeResult(
                score: 74,
                complementaryScore: 0,
                types: []
            )
        )

        XCTAssertTrue(opportunities.isEmpty)
    }

    // MARK: - Ranking

    func testRankingScore() {

        let opportunity = makeOpportunity(
            matchScore: 80,
            opportunityScore: 90
        )

        XCTAssertEqual(
            opportunity.rankingScore,
            87,
            accuracy: 0.000001
        )
    }

    func testHigherOpportunityRanksFirst() {

        let first = makeOpportunity(
            matchScore: 80,
            opportunityScore: 95
        )

        let second = makeOpportunity(
            matchScore: 80,
            opportunityScore: 75
        )

        let ranked = service.rank([
            second,
            first
        ])

        XCTAssertEqual(ranked.first, first)
    }

    func testRankingRemovesDuplicates() {

        let opportunity = makeOpportunity()

        let ranked = service.rank([
            opportunity,
            opportunity
        ])

        XCTAssertEqual(ranked.count, 1)
    }

    func testMaximumOpportunityCount() {

        let opportunities = (0..<30).map { _ in

            makeOpportunity()
        }

        let ranked = service.rank(opportunities)

        XCTAssertEqual(ranked.count, 20)
    }

    func testEmptyRanking() {

        XCTAssertTrue(
            service.rank([]).isEmpty
        )
    }

    // MARK: - Filtering

    func testFilterByOpportunityType() {

        let opportunities = [

            makeOpportunity(
                type: .startupCollaboration
            ),

            makeOpportunity(
                type: .mentorship
            )
        ]

        let filtered = service.filter(
            opportunities,
            by: .mentorship
        )

        XCTAssertEqual(filtered.count, 1)

        XCTAssertEqual(
            filtered.first?.type,
            .mentorship
        )
    }

    func testNilFilterReturnsAllOpportunities() {

        let opportunities = [
            makeOpportunity(),
            makeOpportunity(type: .mentorship)
        ]

        XCTAssertEqual(
            service.filter(opportunities, by: nil),
            opportunities
        )
    }

    func testAvailableOpportunityTypes() {

        let opportunities = [

            makeOpportunity(
                type: .startupCollaboration
            ),

            makeOpportunity(
                type: .startupCollaboration
            ),

            makeOpportunity(
                type: .mentorship
            )
        ]

        let types = service.availableTypes(
            in: opportunities
        )

        XCTAssertEqual(
            types,
            [.startupCollaboration, .mentorship]
        )
    }

    // MARK: - Identity

    func testStableOpportunityIdentity() {

        let opportunity = makeOpportunity()

        XCTAssertEqual(
            opportunity.id,
            "\(opportunity.profile.id.uuidString):\(opportunity.type.rawValue)"
        )
    }

    func testDifferentTypesHaveDifferentIdentities() {

        let profile = UserProfile(name: "Alex")

        let first = ConnectionOpportunity(
            profile: profile,
            type: .startupCollaboration,
            matchScore: 80,
            opportunityScore: 90,
            explanation: "",
            conversationStarter: nil
        )

        let second = ConnectionOpportunity(
            profile: profile,
            type: .mentorship,
            matchScore: 80,
            opportunityScore: 90,
            explanation: "",
            conversationStarter: nil
        )

        XCTAssertNotEqual(first.id, second.id)
    }
}
