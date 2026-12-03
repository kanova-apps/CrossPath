import Foundation
import XCTest
@testable import CrossPath

final class DiscoveryAggregatorTests: XCTestCase {
    func testDuplicatePrefersBluetoothTransport() {
        let profile = UserProfile(name: "Alex", interests: ["Swift"])
        let bluetooth = NearbyUser(id: UUID(), profile: profile, rssi: -70)
        var network = NearbyUser(id: UUID(), profile: profile, rssi: 0)
        network.discoverySource = .localNetwork
        network.alternateProximity = .sharedNetwork
        XCTAssertEqual(DiscoveryAggregator().merge([[network], [bluetooth]]), [bluetooth])
    }
    func testEmptySnapshots() {
        XCTAssertTrue(DiscoveryAggregator().merge([[], []]).isEmpty)
    }
}
