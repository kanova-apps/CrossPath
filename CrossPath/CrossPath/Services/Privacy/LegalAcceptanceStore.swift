import Foundation

@MainActor
struct LegalAcceptanceStore {
    static var key: String {
        NetworkingBuildConfiguration.experimentalDiscoveryEnabled ? "crosspath.legal.acceptedVersion.experimental" : "crosspath.legal.acceptedVersion"
    }
    static var currentVersion: Int {
        NetworkingBuildConfiguration.experimentalDiscoveryEnabled ? 3 : (NetworkingBuildConfiguration.cloudNetworkingEnabled ? 4 : 2)
    }
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var isAccepted: Bool {
        defaults.integer(forKey: Self.key) == Self.currentVersion
    }

    func acceptCurrentVersion() {
        defaults.set(Self.currentVersion, forKey: Self.key)
    }
}
