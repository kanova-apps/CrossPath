import XCTest
@testable import CrossPath

final class NetworkingBuildConfigurationTests: XCTestCase {

    func testBuildEnvironment() {
        #if CROSSPATH_BETA
        XCTAssertEqual(NetworkingBuildConfiguration.environment, .beta)
        #elseif DEBUG
        XCTAssertEqual(NetworkingBuildConfiguration.environment, .debug)
        #else
        XCTAssertEqual(NetworkingBuildConfiguration.environment, .production)
        #endif
    }

    func testExperimentalDiscoveryBuildPolicy() {
        #if DEBUG || CROSSPATH_BETA
        XCTAssertTrue(NetworkingBuildConfiguration.experimentalDiscoveryEnabled)
        #else
        XCTAssertFalse(NetworkingBuildConfiguration.experimentalDiscoveryEnabled)
        #endif
    }

    func testCloudNetworkingBuildPolicy() {
        #if DEBUG || CROSSPATH_BETA || CROSSPATH_PRODUCTION_NETWORKING
        XCTAssertTrue(NetworkingBuildConfiguration.cloudNetworkingEnabled)
        #else
        XCTAssertFalse(NetworkingBuildConfiguration.cloudNetworkingEnabled)
        #endif
    }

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
