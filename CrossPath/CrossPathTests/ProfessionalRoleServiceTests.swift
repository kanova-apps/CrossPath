//
//  ProfessionalRoleServiceTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import XCTest
@testable import CrossPath

final class ProfessionalRoleServiceTests: XCTestCase {

    private let service = ProfessionalRoleService()

    func testEngineerClassification() {

        XCTAssertEqual(
            service.classify("Senior iOS Developer"),
            .engineer
        )
    }

    func testFounderClassification() {

        XCTAssertEqual(
            service.classify("Startup Founder"),
            .founder
        )
    }

    func testCoFounderClassification() {

        XCTAssertEqual(
            service.classify("Co-Founder"),
            .founder
        )
    }

    func testInvestorClassification() {

        XCTAssertEqual(
            service.classify("Angel Investor"),
            .investor
        )
    }

    func testDesignerClassification() {

        XCTAssertEqual(
            service.classify("UI/UX Designer"),
            .designer
        )
    }

    func testDataScientistClassification() {

        XCTAssertEqual(
            service.classify("Machine Learning Engineer"),
            .dataScientist
        )
    }

    func testProductManagerClassification() {

        XCTAssertEqual(
            service.classify("Product Owner"),
            .productManager
        )
    }

    func testStudentClassification() {

        XCTAssertEqual(
            service.classify("Graduate Student"),
            .student
        )
    }

    func testCaseInsensitiveClassification() {

        XCTAssertEqual(
            service.classify("SOFTWARE ENGINEER"),
            .engineer
        )
    }

    func testWhitespaceNormalization() {

        XCTAssertEqual(
            service.classify("  Software   Engineer  "),
            .engineer
        )
    }

    func testEmptyProfession() {

        XCTAssertEqual(
            service.classify(""),
            .unknown
        )
    }

    func testUnknownProfession() {

        XCTAssertEqual(
            service.classify("Registered Nurse"),
            .unknown
        )
    }

    func testPartialWordDoesNotMatch() {

        XCTAssertEqual(
            service.classify("Engineering"),
            .unknown
        )
    }

    func testProfileClassification() {

        let profile = UserProfile(
            name: "Alex",
            profession: "Software Developer"
        )

        XCTAssertEqual(
            service.classify(profile),
            .engineer
        )
    }
}
