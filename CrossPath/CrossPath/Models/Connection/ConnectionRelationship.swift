import Foundation

nonisolated enum ConnectionRelationship: String, Codable, CaseIterable, Identifiable, Sendable {
    case notConnected, sending, outgoingPending, incomingPending, connected, failed, cooldown, blocked, unavailable
    var id: String { rawValue }
    var title: String {
        switch self {
        case .notConnected: "Connect"
        case .sending: "Sending Request..."
        case .outgoingPending: "Request Pending"
        case .incomingPending: "Respond to Request"
        case .connected: "Connected"
        case .failed: "Retry Request"
        case .cooldown: "Request Unavailable"
        case .blocked: "Blocked"
        case .unavailable: "Unavailable"
        }
    }
    var icon: String {
        switch self {
        case .notConnected: "person.badge.plus"
        case .sending: "arrow.up.circle"
        case .outgoingPending: "clock"
        case .incomingPending: "person.crop.circle.badge.questionmark"
        case .connected: "person.crop.circle.badge.checkmark"
        case .failed: "arrow.clockwise"
        case .cooldown: "clock.badge.exclamationmark"
        case .blocked: "hand.raised.fill"
        case .unavailable: "person.crop.circle.badge.xmark"
        }
    }
    var canSendRequest: Bool { self == .notConnected }
    var canRetry: Bool { self == .failed }
    var canRespond: Bool { self == .incomingPending }
    var canCancel: Bool { [.sending, .outgoingPending, .failed].contains(self) }
    var isConnected: Bool { self == .connected }
    var isActionable: Bool { canSendRequest || canRetry || canRespond || canCancel }
}
