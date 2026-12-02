// Centralized, compile-time networking release gate.
// Do not enable public networking until physical-device validation passes.
enum NetworkingBuildConfiguration {
    nonisolated static var secureDiscoveryEnabled: Bool {
        #if DEBUG || CROSSPATH_INTERNAL_NETWORKING
        true
        #else
        false
        #endif
    }

    nonisolated static var encryptedConnectionsEnabled: Bool {
        secureDiscoveryEnabled
    }
}
