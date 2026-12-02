import Foundation

nonisolated enum ConnectionMessageType: String, Codable, CaseIterable, Identifiable, Sendable {
    case request = "req"
    case acknowledgment = "ack"
    case accept = "acc"
    case decline = "dec"
    case cancel = "can"
    var id: String { rawValue }
    var title: String {
        switch self {
        case .request: "Connection Request"
        case .acknowledgment: "Acknowledgment"
        case .accept: "Accept Request"
        case .decline: "Decline Request"
        case .cancel: "Cancel Request"
        }
    }
    var requiresAcknowledgment: Bool { self != .acknowledgment }
    var isResponse: Bool { self == .accept || self == .decline }
}
