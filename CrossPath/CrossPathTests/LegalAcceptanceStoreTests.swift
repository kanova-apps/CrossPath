import Foundation
import XCTest
@testable import CrossPath

final class LegalAcceptanceStoreTests: XCTestCase {
    @MainActor
    func testAcceptanceVersionAndReset() throws {
        let name = "LegalAcceptanceTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = LegalAcceptanceStore(defaults: defaults)
        XCTAssertFalse(store.isAccepted)
        defaults.set(1, forKey: LegalAcceptanceStore.key)
        XCTAssertFalse(store.isAccepted)
        store.acceptCurrentVersion()
        XCTAssertTrue(LegalAcceptanceStore(defaults: defaults).isAccepted)
        let key = LegalAcceptanceStore.key
        defaults.set(LegalAcceptanceStore.currentVersion + 1, forKey: key)
        XCTAssertFalse(store.isAccepted)
        defaults.removeObject(forKey: key)
        XCTAssertFalse(store.isAccepted)
    }
}
