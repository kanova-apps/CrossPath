//
//  ComplementaryMatchingServiceTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import XCTest
@testable import CrossPath

final class ComplementaryMatchingServiceTests: XCTestCase {

    private let service = ComplementaryMatchingService()

    // MARK: - Helpers

    private func profile(
        profession: String,
        intents: [ConnectionIntent] = [.professional]
    ) -> UserProfile {

        UserProfile(
            name: "Test User",
            profession: profession,
            intents: intents
        )
    }

    // MARK: - Complementary Roles

    func testFounderAndEngineer() {

        let result = service.match(
            currentUser: profile(
                profession: "Startup Founder"
            ),
            nearbyUser: profile(
                profession: "iOS Developer"
            )
        )

        XCTAssertEqual(result.score, 0.95)
        XCTAssertEqual(result.percentage, 95)
        XCTAssertTrue(result.hasOpportunity)
    }

    func testFounderAndInvestor() {

        let result = service.match(
            currentUser: profile(
                profession: "Founder"
            ),
            nearbyUser: profile(
                profession: "Investor"
            )
        )

        XCTAssertEqual(result.score, 0.95)
        XCTAssertTrue(result.hasOpportunity)
    }

    func testEngineerAndDesigner() {

        let result = service.match(
            currentUser: profile(
                profession: "Software Engineer"
            ),
            nearbyUser: profile(
                profession: "UI/UX Designer"
            )
        )

        XCTAssertEqual(result.score, 0.90)
        XCTAssertTrue(result.hasOpportunity)
    }

    func testResearcherAndDataScientist() {

        let result = service.match(
            currentUser: profile(
                profession: "Researcher"
            ),
            nearbyUser: profile(
                profession: "Data Scientist"
            )
        )

        XCTAssertEqual(result.score, 0.90)
        XCTAssertTrue(result.hasOpportunity)
    }

    func testStudentAndMentor() {

        let result = service.match(
            currentUser: profile(
                profession: "Student",
                intents: [.study]
            ),
            nearbyUser: profile(
                profession: "Mentor"
            )
        )

        XCTAssertEqual(result.score, 0.95)
        XCTAssertTrue(result.hasOpportunity)
    }

    // MARK: - Unsupported Roles

    func testSameProfessionalRoles() {

        let result = service.match(
            currentUser: profile(
                profession: "iOS Developer"
            ),
            nearbyUser: profile(
                profession: "Android Developer"
            )
        )

        XCTAssertEqual(result.score, 0)
        XCTAssertFalse(result.hasOpportunity)
    }

    func testUnknownProfessionalRole() {

        let result = service.match(
            currentUser: profile(
                profession: "Registered Nurse"
            ),
            nearbyUser: profile(
                profession: "Founder"
            )
        )

        XCTAssertEqual(result.score, 0)
        XCTAssertFalse(result.hasOpportunity)
    }

    func testUnrelatedRoles() {

        let result = service.match(
            currentUser: profile(
                profession: "Investor"
            ),
            nearbyUser: profile(
                profession: "Photographer"
            )
        )

        XCTAssertEqual(result.score, 0)
        XCTAssertTrue(result.opportunities.isEmpty)
    }

    func testEmptyProfiles() {

        let result = service.match(
            currentUser: UserProfile(),
            nearbyUser: UserProfile()
        )

        XCTAssertEqual(result, .zero)
    }

    // MARK: - Connection Intents

    func testStartupIntent() {

        let result = service.match(
            currentUser: profile(
                profession: "Founder",
                intents: [.startup]
            ),
            nearbyUser: profile(
                profession: "Engineer",
                intents: [.startup]
            )
        )

        XCTAssertTrue(result.hasOpportunity)
    }

    func testFriendshipOnlyIntent() {

        let result = service.match(
            currentUser: profile(
                profession: "Founder",
                intents: [.friendship]
            ),
            nearbyUser: profile(
                profession: "Engineer"
            )
        )

        XCTAssertEqual(result.score, 0)
        XCTAssertFalse(result.hasOpportunity)
    }

    func testNearbyUserHasUnrelatedIntent() {

        let result = service.match(
            currentUser: profile(
                profession: "Founder"
            ),
            nearbyUser: profile(
                profession: "Engineer",
                intents: [.travel]
            )
        )

        XCTAssertEqual(result.score, 0)
    }

    func testEmptyConnectionIntents() {

        let result = service.match(
            currentUser: profile(
                profession: "Founder",
                intents: []
            ),
            nearbyUser: profile(
                profession: "Engineer"
            )
        )

        XCTAssertEqual(result.score, 0)
    }

    // MARK: - Symmetry

    func testMatchingIsSymmetric() {

        let first = profile(
            profession: "Founder"
        )

        let second = profile(
            profession: "Engineer"
        )

        let forward = service.match(
            currentUser: first,
            nearbyUser: second
        )

        let reverse = service.match(
            currentUser: second,
            nearbyUser: first
        )

        XCTAssertEqual(
            forward.score,
            reverse.score
        )

        XCTAssertEqual(
            forward.opportunities,
            reverse.opportunities
        )

        XCTAssertEqual(
            forward.currentUserRole,
            reverse.nearbyUserRole
        )
    }

    // MARK: - Result Validation

    func testOpportunityDescription() {

        let result = service.match(
            currentUser: profile(
                profession: "Founder"
            ),
            nearbyUser: profile(
                profession: "Engineer"
            )
        )

        XCTAssertEqual(
            result.opportunities,
            ["Potential startup product collaboration"]
        )
    }

    func testScoreRange() {

        let result = service.match(
            currentUser: profile(
                profession: "Founder"
            ),
            nearbyUser: profile(
                profession: "Investor"
            )
        )

        XCTAssertTrue(
            (0...1).contains(result.score)
        )

        XCTAssertTrue(
            (0...100).contains(result.percentage)
        )
    }
    
    func testStructuredOpportunityType() {

        let result = service.match(
            currentUser: profile(
                profession: "Founder"
            ),
            nearbyUser: profile(
                profession: "Engineer"
            )
        )

        XCTAssertEqual(
            result.opportunityTypes,
            [.startupCollaboration]
        )
    }
}
