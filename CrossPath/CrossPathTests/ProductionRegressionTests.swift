import Foundation
import XCTest
@testable import CrossPath

final class ProductionRegressionTests: XCTestCase {
    func testSameNameDoesNotMergeDistinctIdentities() {
        let a = NearbyUser(id: UUID(), profile: UserProfile(name: "Alex"), rssi: -60)
        let b = NearbyUser(id: UUID(), profile: UserProfile(name: "Alex"), rssi: -40)
        let result = ProfileDeduplicationService().deduplicate([a, b])
        XCTAssertEqual(Set(result.map(\.id)), Set([a.id, b.id]))
    }

    @MainActor
    func testBlockedIdentityRemainsHiddenAcrossPeerIDsAndStoreReload() throws {
        let suite = "CrossPathTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let profile = UserProfile(name: "Alex")
        let store = BlockedProfileStore(defaults: defaults)
        XCTAssertTrue(BlockedProfileService(store: store).block(profile))
        let reloaded = BlockedProfileService(store: BlockedProfileStore(defaults: defaults))
        let peers = [-40, -70].map { NearbyUser(id: UUID(), profile: profile, rssi: $0) }
        XCTAssertTrue(reloaded.filter(peers).isEmpty)
    }
}
