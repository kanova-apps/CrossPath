import XCTest
import CoreLocation
@testable import CrossPath

final class UnifiedDiscoveryTests: XCTestCase {
    @MainActor func testLocationFixFreshness() {
        let now = Date()
        func fix(_ age: TimeInterval, accuracy: Double = 100) -> CLLocation {
            CLLocation(coordinate: CLLocationCoordinate2D(latitude: 43.7, longitude: -79.4), altitude: 0, horizontalAccuracy: accuracy, verticalAccuracy: -1, timestamp: now.addingTimeInterval(-age))
        }
        XCTAssertTrue(GeographicLocation.validFix(fix(0), now: now))
        XCTAssertFalse(GeographicLocation.validFix(fix(60), now: now))
        XCTAssertFalse(GeographicLocation.validFix(fix(-6), now: now))
        XCTAssertFalse(GeographicLocation.validFix(fix(0, accuracy: -1), now: now))
    }
    func testOverlap() {
        XCTAssertEqual(UnifiedDiscoveryEntry.score(["Swift", "AI"], [" swift ", "iOS"]), 33)
        XCTAssertEqual(UnifiedDiscoveryEntry.score([], []), 0)
        XCTAssertEqual(UnifiedDiscoveryEntry.score(["AI", "ai"], ["AI"]), 100)
    }
    @MainActor
    func testIdentityNamespaces() {
        let id = UUID()
        XCTAssertNotEqual(
            UnifiedDiscoveryEntry.ID.local(id),
            .cloud(id)
        )
    }
    @MainActor
    func testResultsKeepCloudAndLocalSeparateAndDeduplicate() {
        let id = UUID()
        let local = UnifiedDiscoveryEntry(id: .local(id), name: "Alex", profession: "Engineer", interests: ["Swift"], source: "Bluetooth", score: 50)
        let cloud = UnifiedDiscoveryEntry(id: .cloud(id), name: "Alex", profession: "Engineer", interests: ["Swift"], source: "GPS", score: 50)
        let rows = UnifiedDiscoveryEntry.results([local, cloud, local], source: "All", minimum: 0, query: "")
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows.map(\.id), [.cloud(id), .local(id)])
        XCTAssertEqual(UnifiedDiscoveryEntry.results([local, cloud], source: "GPS", minimum: 50, query: " swift "), [cloud])
        XCTAssertTrue(UnifiedDiscoveryEntry.results([local, cloud], source: "All", minimum: 60, query: "").isEmpty)
    }
}
