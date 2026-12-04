enum NetworkingBuildConfiguration {
    enum Environment: String, Sendable {
        case debug, beta, production
    }

    nonisolated static var environment: Environment {
        #if CROSSPATH_BETA
        return .beta
        #elseif DEBUG
        return .debug
        #else
        return .production
        #endif
    }

    // Experimental networking is available in Debug and Beta only.
    nonisolated static var experimentalDiscoveryEnabled: Bool {
        environment != .production
    }

    // Production activation is deliberately opt-in until privacy and session isolation are complete.
    nonisolated static var cloudNetworkingEnabled: Bool {
        #if CROSSPATH_PRODUCTION_NETWORKING
        return true
        #else
        return experimentalDiscoveryEnabled
        #endif
    }

    nonisolated static var secureDiscoveryEnabled: Bool { true }
    nonisolated static var encryptedConnectionsEnabled: Bool { true }
}
