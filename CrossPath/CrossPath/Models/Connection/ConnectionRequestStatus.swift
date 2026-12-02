import Foundation

nonisolated enum ConnectionRequestStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case sending, pending, accepted, declined, cancelled, expired, failed
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var icon: String {
        switch self {
        case .sending: "arrow.up.circle"
        case .pending: "clock"
        case .accepted: "checkmark.circle.fill"
        case .declined: "xmark.circle"
        case .cancelled: "minus.circle"
        case .expired: "clock.badge.xmark"
        case .failed: "exclamationmark.circle"
        }
    }
    var isTerminal: Bool { [.accepted, .declined, .cancelled, .expired].contains(self) }
    var isActive: Bool { self == .sending || self == .pending }
    var canRetry: Bool { self == .failed }
    var canCancel: Bool { isActive || canRetry }
    var canRespond: Bool { self == .pending }
}
