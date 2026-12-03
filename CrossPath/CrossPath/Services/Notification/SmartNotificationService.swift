import Foundation
import Combine
import UserNotifications

@MainActor final class SmartNotificationService: ObservableObject {
    @Published var preferences: NotificationPreferences {
        didSet {
            guard !suspended else { return }
            if let data = try? JSONEncoder().encode(preferences) { defaults.set(data, forKey: key) }
            if !preferences.enabled { center.removePendingNotificationRequests(withIdentifiers: Array(pendingIDs)) }
        }
    }
    @Published private(set) var authorization = "Not checked"
    private var suspended = false
    func suspendForReset() {
        suspended = true
        preferences = .init()
        pendingIDs.removeAll()
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }
    private let defaults: UserDefaults
    private let key = "crosspath.notifications.preferences.v1"
    private let center = UNUserNotificationCenter.current()
    private let cooldown: NotificationCooldownService
    private var pendingIDs = Set<String>()
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        cooldown = NotificationCooldownService(defaults: defaults)
        preferences = defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(NotificationPreferences.self, from: $0) } ?? .init()
    }
    func refreshAuthorization() async {
        let settings = await center.notificationSettings()
        authorization = switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: "Allowed"
        case .denied: "Denied — change in iOS Settings"
        default: "Not requested"
        }
    }
    func requestPermission() async {
        guard !suspended else { return }
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound])
            guard !suspended else { return }
            preferences.enabled = granted
        } catch { if !suspended { preferences.enabled = false } }
        await refreshAuthorization()
    }
    func notify(_ type: SmartNotificationType, localID: UUID, subjectID: UUID, score: Int = 0) {
        let p = preferences
        guard !suspended, p.enabled else { return }
        switch type {
        case .match: guard p.matches, score >= p.minimumScore else { return }
        case .goal: guard p.goals else { return }
        case .request: guard p.requests else { return }
        case .chat: guard p.chatMessages == true else { return }
        }
        let id = "crosspath.\(localID).\(type.rawValue).\(subjectID)"
        let interval = type == .request ? 30.0 * 86400 : Double(max(30, min(1440, p.cooldownMinutes))) * 60
        guard cooldown.claim(id, interval: interval) else { return }
        let content = UNMutableNotificationContent()
        content.title = switch type {
        case .match: "New nearby match"
        case .goal: "Networking opportunity"
        case .request: "New connection request"
        case .chat: "New private message"
        }
        content.body = "Open CrossPath to see details."
        content.sound = .default
        pendingIDs.insert(id)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil)) { _ in }
    }
}

final class CrossPathNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
