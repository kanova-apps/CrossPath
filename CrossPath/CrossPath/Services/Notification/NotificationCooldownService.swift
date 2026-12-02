import Foundation

@MainActor final class NotificationCooldownService {
    private let defaults: UserDefaults
    private let key = "crosspath.notifications.cooldowns.v1"
    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    func claim(_ id: String, interval: TimeInterval, now: Date = .now) -> Bool {
        var entries = defaults.dictionary(forKey: key) as? [String: Double] ?? [:]
        let time = now.timeIntervalSince1970
        entries = entries.filter { time - $0.value < 30 * 86400 }
        if let previous = entries[id], time - previous < interval { return false }
        guard entries.count < 5000 || entries[id] != nil else { return false }
        entries[id] = time
        defaults.set(entries, forKey: key)
        return true
    }
}
