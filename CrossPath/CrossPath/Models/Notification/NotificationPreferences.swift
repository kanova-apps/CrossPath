import Foundation

nonisolated struct NotificationPreferences: Codable, Equatable, Sendable {
    var enabled = false
    var matches = true
    var goals = true
    var requests = true
    var chatMessages: Bool? = nil
    var minimumScore = 85
    var cooldownMinutes = 60
}

nonisolated enum SmartNotificationType: String, Sendable {
    case match, goal, request, chat
}
