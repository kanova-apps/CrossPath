enum NetworkingBuildConfiguration {

    // Wi-Fi remains a preview until device and reporting coverage is validated.
    nonisolated static var experimentalDiscoveryEnabled: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }

    nonisolated static var secureDiscoveryEnabled: Bool {
        true
    }

    nonisolated static var encryptedConnectionsEnabled: Bool {
        true
    }
}
