import Foundation
import XCTest
@testable import CrossPath

final class ProfileCompletionServiceTests: XCTestCase {
    func testDefault() throws {
        let r = ProfileCompletionService().evaluate(UserProfile())
        XCTAssertEqual(r.score, 10)
        XCTAssertEqual(r.nextSuggestion, .interests)
    }

    func testComplete() throws {
        let p = UserProfile(name: "Alex", profession: "Engineer", bio: String(repeating: "a", count: 30), interests: ["Swift", "AI", "Travel"], availability: UserAvailability(expiresAt: nil))
        let r = ProfileCompletionService().evaluate(p)
        XCTAssertEqual(r.score, 100)
        XCTAssertTrue(r.isComplete)
        XCTAssertNil(r.nextSuggestion)
    }

    func testBiographyBoundary() throws {
        let s = ProfileCompletionService()
        XCTAssertFalse(s.evaluate(UserProfile(bio: String(repeating: "a", count: 29))).completedItems.contains(.biography))
        XCTAssertTrue(s.evaluate(UserProfile(bio: String(repeating: "a", count: 30))).completedItems.contains(.biography))
    }

    func testDuplicateInterests() throws {
        let r = ProfileCompletionService().evaluate(UserProfile(interests: ["Swift", "swift", " ", "AI"]))
        XCTAssertFalse(r.completedItems.contains(.interests))
    }

    func testEmptyIntents() throws {
        XCTAssertEqual(ProfileCompletionService().evaluate(UserProfile(intents: [])).score, 0)
    }

}
