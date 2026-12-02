import Foundation

nonisolated enum ConnectionRequestDirection: String, Codable, CaseIterable, Identifiable, Sendable {
    case incoming, outgoing
    var id: String { rawValue }
    var title: String { self == .incoming ? "Incoming" : "Sent" }
    var icon: String { self == .incoming ? "arrow.down.left.circle" : "arrow.up.right.circle" }
}
