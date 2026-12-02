//
//  MatchExplanationServiceTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import XCTest
@testable import CrossPath

final class MatchExplanationServiceTests: XCTestCase {

    private let service = MatchExplanationService()

    // MARK: - Fixtures

    private func makeResult(
        sharedInterests: [String] = [],
        sharedIntents: [ConnectionIntent] = [],
        semanticInterestScore: Double = 0,
        semanticProfessionScore: Double = 0,
        semanticBiographyScore: Double = 0,
        complementary: ComplementaryMatchResult = .zero
    ) -> HybridMatchResult {

        let ruleBasedResult = MatchResult(
            score: 50,
            interestScore: sharedInterests.isEmpty ? 0 : 1,
            intentScore: sharedIntents.isEmpty ? 0 : 1,
            professionScore: 0,
            biographyScore: 0,
            sharedInterests: sharedInterests,
            sharedIntents: sharedIntents,
            reasons: []
        )

        let semanticResult = SemanticMatchResult(
            interestScore: semanticInterestScore,
            professionScore: semanticProfessionScore,
            biographyScore: semanticBiographyScore,
            overallScore:
                semanticInterestScore * 0.50 +
                semanticProfessionScore * 0.30 +
                semanticBiographyScore * 0.20
        )

        return HybridMatchResult(
            ruleBasedResult: ruleBasedResult,
            semanticResult: semanticResult,
            complementaryResult: complementary,
            semanticBonus: 0,
            complementaryBonus: 0,
            score: 50
        )
    }

    private func founderEngineerMatch()
        -> ComplementaryMatchResult {

        ComplementaryMatchResult(
            currentUserRole: .founder,
            nearbyUserRole: .engineer,
            score: 0.95,
            opportunities: [
                "Potential startup product collaboration"
            ]
        )
    }

    // MARK: - Shared Interests

    func testSharedInterestExplanation() {

        let result = makeResult(
            sharedInterests: ["Swift", "AI"]
        )

        let explanation = service.explain(result)

        XCTAssertEqual(
            explanation.primaryExplanation?.type,
            .sharedInterests
        )

        XCTAssertEqual(
            explanation.primaryExplanation?.message,
            "You share interests in Swift, AI."
        )
    }

    func testMaximumDisplayedInterests() {

        let result = makeResult(
            sharedInterests: [
                "Swift",
                "AI",
                "Photography",
                "Travel",
                "Sports"
            ]
        )

        let explanation = service.explain(result)

        XCTAssertEqual(
            explanation.primaryExplanation?.message,
            "You share interests in Swift, AI, Photography and 2 more."
        )
    }

    // MARK: - Shared Intents

    func testSharedIntentExplanation() {

        let result = makeResult(
            sharedIntents: [.startup]
        )

        let explanation = service.explain(result)

        XCTAssertEqual(
            explanation.primaryExplanation?.type,
            .sharedIntents
        )
    }

    // MARK: - Semantic Explanations

    func testSemanticInterestExplanation() {

        let result = makeResult(
            semanticInterestScore: 0.85
        )

        let explanation = service.explain(result)

        XCTAssertEqual(
            explanation.primaryExplanation?.type,
            .semanticInterests
        )
    }

    func testLowSemanticScoreIsIgnored() {

        let result = makeResult(
            semanticInterestScore: 0.69
        )

        let explanation = service.explain(result)

        XCTAssertFalse(
            explanation.explanations.contains {
                $0.type == .semanticInterests
            }
        )
    }

    func testSemanticThresholdIsInclusive() {

        let result = makeResult(
            semanticInterestScore: 0.70
        )

        let explanation = service.explain(result)

        XCTAssertTrue(
            explanation.explanations.contains {
                $0.type == .semanticInterests
            }
        )
    }

    func testDuplicateInterestExplanationIsAvoided() {

        let result = makeResult(
            sharedInterests: ["Swift"],
            semanticInterestScore: 0.90
        )

        let explanation = service.explain(result)

        XCTAssertFalse(
            explanation.explanations.contains {
                $0.type == .semanticInterests
            }
        )
    }

    func testSemanticProfessionExplanation() {

        let result = makeResult(
            semanticProfessionScore: 0.85
        )

        let explanation = service.explain(result)

        XCTAssertEqual(
            explanation.primaryExplanation?.type,
            .semanticProfession
        )
    }

    func testSemanticBiographyExplanation() {

        let result = makeResult(
            semanticBiographyScore: 0.80
        )

        let explanation = service.explain(result)

        XCTAssertEqual(
            explanation.primaryExplanation?.type,
            .semanticBiography
        )
    }

    // MARK: - Complementary Explanations

    func testComplementaryOpportunityExplanation() {

        let result = makeResult(
            complementary: founderEngineerMatch()
        )

        let explanation = service.explain(result)

        XCTAssertTrue(explanation.hasOpportunity)

        XCTAssertEqual(
            explanation.primaryExplanation?.type,
            .complementaryRoles
        )
    }

    func testComplementaryExplanationHasPriority() {

        let result = makeResult(
            sharedInterests: ["AI"],
            sharedIntents: [.startup],
            complementary: founderEngineerMatch()
        )

        let explanation = service.explain(result)

        XCTAssertEqual(
            explanation.primaryExplanation?.type,
            .complementaryRoles
        )
    }

    func testMaximumExplanationCount() {

        let result = makeResult(
            sharedInterests: ["Swift"],
            sharedIntents: [.startup],
            semanticProfessionScore: 0.90,
            semanticBiographyScore: 0.90,
            complementary: ComplementaryMatchResult(
                currentUserRole: .founder,
                nearbyUserRole: .engineer,
                score: 0.95,
                opportunities: [
                    "Opportunity A",
                    "Opportunity B",
                    "Opportunity C"
                ]
            )
        )

        let explanation = service.explain(result)

        XCTAssertEqual(
            explanation.explanations.count,
            5
        )
    }

    // MARK: - Conversation Starters

    func testInterestConversationStarter() {

        let result = makeResult(
            sharedInterests: ["Swift"]
        )

        let explanation = service.explain(result)

        XCTAssertEqual(
            explanation.conversationStarter,
            "What got you interested in Swift?"
        )
    }

    func testStartupConversationStarter() {

        let result = makeResult(
            complementary: founderEngineerMatch()
        )

        let explanation = service.explain(result)

        XCTAssertEqual(
            explanation.conversationStarter,
            "What kind of startup projects are you currently interested in?"
        )
    }

    func testProfessionalConversationStarter() {

        let result = makeResult(
            sharedIntents: [.professional]
        )

        let explanation = service.explain(result)

        XCTAssertEqual(
            explanation.conversationStarter,
            "What kind of projects are you working on these days?"
        )
    }

    // MARK: - Fallback

    func testFallbackExplanation() {

        let result = makeResult()

        let explanation = service.explain(result)

        XCTAssertEqual(
            explanation.primaryExplanation?.type,
            .general
        )

        XCTAssertFalse(
            explanation.hasMeaningfulExplanation
        )

        XCTAssertFalse(explanation.hasOpportunity)

        XCTAssertNil(explanation.conversationStarter)
    }

    // MARK: - Stable Identity

    func testExplanationIdentityIsStable() {

        let result = makeResult(
            sharedInterests: ["Swift"],
            sharedIntents: [.professional]
        )

        let first = service.explain(result)

        let second = service.explain(result)

        XCTAssertEqual(
            first.explanations.map(\.id),
            second.explanations.map(\.id)
        )

        XCTAssertEqual(first, second)
    }

    func testComputedExplanationProperty() {

        let result = makeResult(
            sharedInterests: ["Swift"]
        )

        XCTAssertEqual(
            result.explanation,
            service.explain(result)
        )
    }
}
