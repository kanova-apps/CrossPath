import Foundation
import XCTest
@testable import CrossPath

final class MatchingServiceTests: XCTestCase {
    func testFullMatch() throws {
        let p = UserProfile(name: "Alex", profession: "Engineer", bio: "Building mobile applications", interests: ["Swift"], intents: [.professional])
        XCTAssertEqual(MatchingService.matchScore(between: p, and: p), 100)
    }

    func testNoMatch() throws {
        let a = UserProfile(name: "A", interests: ["Swift"], intents: [.professional])
        let b = UserProfile(name: "B", interests: ["Painting"], intents: [.sports])
        XCTAssertEqual(MatchingService.matchScore(between: a, and: b), 0)
    }

    func testEmptyFeatures() throws {
        let p = UserProfile(intents: [])
        XCTAssertEqual(MatchingService.matchScore(between: p, and: p), 0)
    }

    func testNormalizedInterests() throws {
        let a = UserProfile(interests: ["Swift", " AI ", "swift"])
        let b = UserProfile(interests: ["swift", "ai"])
        XCTAssertEqual(MatchingService().commonInterests(a, b), ["Swift", "AI"])
    }

    func testPartialOverlap() throws {
        let a = UserProfile(interests: ["Swift", "Painting"], intents: [])
        let b = UserProfile(interests: ["Swift", "Travel"], intents: [])
        let result = MatchingService.match(between: a, and: b)
        XCTAssertEqual(result.interestScore, 1.0 / 3.0, accuracy: 0.0001)
        XCTAssertEqual(result.score, 15)
    }

    func testSymmetry() throws {
        let a = UserProfile(interests: ["Swift"])
        let b = UserProfile(interests: ["Swift", "Travel"])
        XCTAssertEqual(MatchingService.matchScore(between: a, and: b), MatchingService.matchScore(between: b, and: a))
    }

}
