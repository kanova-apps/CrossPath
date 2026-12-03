import Foundation

@MainActor
struct LegalAcceptanceStore {
    static let key = "crosspath.legal.acceptedVersion"
    static let currentVersion = 1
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
