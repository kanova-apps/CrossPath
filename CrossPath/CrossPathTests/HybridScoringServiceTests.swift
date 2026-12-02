//
//  HybridScoringServiceTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import XCTest
@testable import CrossPath

final class HybridScoringServiceTests: XCTestCase {

    private let service = HybridScoringService()

    // MARK: - Baseline

    func testBaselineIsPreserved() {

        let result = service.calculate(
            ruleBasedScore: 65,
            semanticScore: 0,
            complementaryScore: 0
        )

        XCTAssertEqual(result.score, 65)
        XCTAssertEqual(result.semanticBonus, 0)
        XCTAssertEqual(result.complementaryBonus, 0)
    }

    func testZeroScores() {

        let result = service.calculate(
            ruleBasedScore: 0,
            semanticScore: 0,
            complementaryScore: 0
        )

        XCTAssertEqual(result.score, 0)
    }

    func testPerfectScore() {

        let result = service.calculate(
            ruleBasedScore: 100,
            semanticScore: 1,
            complementaryScore: 1
        )

        XCTAssertEqual(result.score, 100)
        XCTAssertEqual(result.semanticBonus, 0)
        XCTAssertEqual(result.complementaryBonus, 0)
    }

    // MARK: - Semantic Matching

    func testSemanticBonus() {

        let result = service.calculate(
            ruleBasedScore: 50,
            semanticScore: 0.80,
            complementaryScore: 0
        )

        XCTAssertEqual(result.score, 66)

        XCTAssertEqual(
            result.semanticBonus,
            16,
            accuracy: 0.000001
        )
    }

    func testLowSemanticScoreIsIgnored() {

        let result = service.calculate(
            ruleBasedScore: 50,
            semanticScore: 0.59,
            complementaryScore: 0
        )

        XCTAssertEqual(result.score, 50)
        XCTAssertEqual(result.semanticBonus, 0)
    }

    func testSemanticThresholdIsInclusive() {

        let result = service.calculate(
            ruleBasedScore: 50,
            semanticScore: 0.60,
            complementaryScore: 0
        )

        XCTAssertEqual(result.score, 62)

        XCTAssertEqual(
            result.semanticBonus,
            12,
            accuracy: 0.000001
        )
    }

    // MARK: - Complementary Matching

    func testComplementaryBonus() {

        let result = service.calculate(
            ruleBasedScore: 50,
            semanticScore: 0,
            complementaryScore: 0.90
        )

        XCTAssertEqual(result.score, 77)

        XCTAssertEqual(
            result.complementaryBonus,
            27,
            accuracy: 0.000001
        )
    }

    func testCombinedBonuses() {

        let result = service.calculate(
            ruleBasedScore: 50,
            semanticScore: 0.80,
            complementaryScore: 0.90
        )

        XCTAssertEqual(result.score, 84)

        XCTAssertEqual(
            result.semanticBonus,
            16,
            accuracy: 0.000001
        )

        XCTAssertEqual(
            result.complementaryBonus,
            18.36,
            accuracy: 0.000001
        )
    }

    // MARK: - Invalid Inputs

    func testNegativeInputs() {

        let result = service.calculate(
            ruleBasedScore: -10,
            semanticScore: -0.5,
            complementaryScore: -1
        )

        XCTAssertEqual(result.score, 0)
    }

    func testInputsAboveMaximum() {

        let result = service.calculate(
            ruleBasedScore: 150,
            semanticScore: 2,
            complementaryScore: 3
        )

        XCTAssertEqual(result.score, 100)
    }

    func testNaNScores() {

        let result = service.calculate(
            ruleBasedScore: 50,
            semanticScore: .nan,
            complementaryScore: .nan
        )

        XCTAssertEqual(result.score, 50)
    }

    func testInfiniteScores() {

        let result = service.calculate(
            ruleBasedScore: 50,
            semanticScore: .infinity,
            complementaryScore: -.infinity
        )

        XCTAssertEqual(result.score, 50)
    }

    // MARK: - Invariants

    func testScoreNeverFallsBelowBaseline() {

        for baseline in 0...100 {

            let result = service.calculate(
                ruleBasedScore: baseline,
                semanticScore: 0.75,
                complementaryScore: 0.90
            )

            XCTAssertGreaterThanOrEqual(
                result.score,
                baseline
            )
        }
    }

    func testScoreAlwaysWithinValidRange() {

        for baseline in 0...100 {

            for semantic in 0...10 {

                for complementary in 0...10 {

                    let result = service.calculate(
                        ruleBasedScore: baseline,
                        semanticScore: Double(semantic) / 10,
                        complementaryScore: Double(complementary) / 10
                    )

                    XCTAssertTrue(
                        (0...100).contains(result.score)
                    )
                }
            }
        }
    }
}
