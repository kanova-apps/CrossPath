import Foundation

nonisolated struct Connection: Identifiable, Codable, Equatable, Sendable {
    let localProfileID: UUID
    let remoteProfileID: UUID
    let requestID: UUID
    var id: UUID { remoteProfileID }
    var profile: UserProfile
    let connectedAt: Date
    var updatedAt: Date
    var lastEncounterAt: Date?

    init(localProfileID: UUID, requestID: UUID, profile: UserProfile,
         connectedAt: Date = .now, updatedAt: Date? = nil, lastEncounterAt: Date? = nil) {
        self.localProfileID = localProfileID
        self.remoteProfileID = profile.id
        self.requestID = requestID
        self.profile = profile
        self.connectedAt = connectedAt
        self.updatedAt = updatedAt ?? connectedAt
        self.lastEncounterAt = lastEncounterAt
    }
    var isValid: Bool {
        localProfileID != remoteProfileID && profile.id == remoteProfileID &&
            profile.isValid && updatedAt >= connectedAt
    }
    var name: String { profile.name }
    var profession: String { profile.profession }
    var initials: String { profile.initials }
}
