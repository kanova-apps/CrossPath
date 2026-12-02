import XCTest
@testable import CrossPath

final class NetworkingBuildConfigurationTests: XCTestCase {
    @MainActor
    func testNetworkingBuildGate() {
        #if DEBUG || CROSSPATH_INTERNAL_NETWORKING
        XCTAssertTrue(NetworkingBuildConfiguration.secureDiscoveryEnabled)
        XCTAssertTrue(NetworkingBuildConfiguration.encryptedConnectionsEnabled)
        #else
        XCTAssertFalse(NetworkingBuildConfiguration.secureDiscoveryEnabled)
        XCTAssertFalse(NetworkingBuildConfiguration.encryptedConnectionsEnabled)
        #endif
    }

    @MainActor
    func testConnectionsRequireDiscovery() {
        XCTAssertFalse(NetworkingBuildConfiguration.encryptedConnectionsEnabled &&
                       !NetworkingBuildConfiguration.secureDiscoveryEnabled)
    }
}
