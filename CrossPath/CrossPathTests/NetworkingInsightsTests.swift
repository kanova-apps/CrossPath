import XCTest
@testable import CrossPath

final class NetworkingInsightsTests: XCTestCase {
    @MainActor func testUniquePeopleAndConversion() {
        let id = UUID()
        let rows = [NetworkingActivity(profileID: id, day: .now, score: 80, opportunityTypes: ["job"]), NetworkingActivity(profileID: id, day: .now.addingTimeInterval(-86400), score: 60, opportunityTypes: ["job"])]
        let result = NetworkingInsights(activity: rows)
        XCTAssertEqual(result.people.count, 1)
        XCTAssertEqual(result.strong, 1)
        XCTAssertEqual(result.average, 70)
        XCTAssertEqual(result.opportunities, 1)
        XCTAssertEqual(result.conversion(connected: [id]), 1)
        XCTAssertNil(NetworkingInsights(activity: []).average)
    }
}
