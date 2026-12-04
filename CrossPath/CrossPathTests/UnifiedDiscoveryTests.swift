import XCTest
@testable import CrossPath

final class UnifiedDiscoveryTests: XCTestCase {
    func testOverlap() {
        XCTAssertEqual(UnifiedDiscoveryEntry.score(["Swift", "AI"], [" swift ", "iOS"]), 33)
        XCTAssertEqual(UnifiedDiscoveryEntry.score([], []), 0)
        XCTAssertEqual(UnifiedDiscoveryEntry.score(["AI", "ai"], ["AI"]), 100)
    }
    func testIdentityNamespaces() {
        let id = UUID()
        XCTAssertNotEqual(UnifiedDiscoveryEntry.ID.local(id), .cloud(id))
    }
}
