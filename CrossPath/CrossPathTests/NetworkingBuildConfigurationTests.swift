import XCTest
@testable import CrossPath

final class NetworkingBuildConfigurationTests: XCTestCase {

    @MainActor
    func testSecureDiscoveryEnabled() {
        XCTAssertTrue(
            NetworkingBuildConfiguration.secureDiscoveryEnabled
        )
    }

    @MainActor
    func testEncryptedConnectionsEnabled() {
        XCTAssertTrue(
            NetworkingBuildConfiguration.encryptedConnectionsEnabled
        )
    }

    @MainActor
    func testConnectionsRequireDiscovery() {
        XCTAssertFalse(
            NetworkingBuildConfiguration.encryptedConnectionsEnabled &&
            !NetworkingBuildConfiguration.secureDiscoveryEnabled
        )
    }
}
