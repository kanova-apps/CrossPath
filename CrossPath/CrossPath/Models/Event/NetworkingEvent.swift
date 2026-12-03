import Foundation

nonisolated enum EventCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case technology, careerFair, startup, conference, university, business, social, community, sports, custom
    var id: String { rawValue }
    var title: String {
        switch self {
        case .careerFair: "Career Fair"
        case .social: "Social Meetup"
        default: rawValue.capitalized
        }
    }
}

nonisolated struct EventPresence: Codable, Equatable, Sendable {
    let id: UUID
    let expiresAt: Date
    enum CodingKeys: String, CodingKey { case id = "i", expiresAt = "x" }
    func matches(_ event: NetworkingEvent, at date: Date = .now) -> Bool {
        id == event.id && expiresAt > date && event.endsAt > date && expiresAt == event.endsAt
    }
}

nonisolated struct NetworkingEvent: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let name: String
    let category: EventCategory
    let startsAt: Date
    let endsAt: Date
    var presence: EventPresence { .init(id: id, expiresAt: endsAt) }
    func isValid(at date: Date = .now) -> Bool {
        ContentModerationService.allows(name) &&
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && name.utf8.count <= 120 &&
        startsAt <= date.addingTimeInterval(120) && endsAt > date && endsAt > startsAt &&
        endsAt.timeIntervalSince(startsAt) <= 86400
    }
}

nonisolated struct EventSummary: Identifiable, Codable, Equatable, Sendable {
    var id: UUID { event.id }
    let event: NetworkingEvent
    let endedAt: Date
    let discoveredCount: Int
    let strongMatchCount: Int
    let localConnectionCount: Int
}

nonisolated enum EventInvitationCodec {
    static let prefix = "crosspath:event:1:"
    static func encode(_ event: NetworkingEvent, at date: Date = .now) throws -> String {
        guard event.isValid(at: date) else { throw EventModeError.invalidInvitation }
        return prefix + (try JSONEncoder().encode(event)).base64EncodedString()
    }
    static func decode(_ text: String, at date: Date = .now) throws -> NetworkingEvent {
        guard text.utf8.count <= 2048, text.hasPrefix(prefix),
              let data = Data(base64Encoded: String(text.dropFirst(prefix.count))),
              let event = try? JSONDecoder().decode(NetworkingEvent.self, from: data),
              event.isValid(at: date) else { throw EventModeError.invalidInvitation }
        return event
    }
}

nonisolated enum EventModeError: LocalizedError {
    case invalidInvitation, alreadyActive, profileTooLarge
    var errorDescription: String? {
        switch self {
        case .invalidInvitation: "Invalid or expired event invitation."
        case .alreadyActive: "End your current event first."
        case .profileTooLarge: "Your profile is too large for event discovery. Shorten your bio or interests first."
        }
    }
}
