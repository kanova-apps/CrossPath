import Foundation

nonisolated struct ConnectionRequest: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let senderID: UUID
    let recipientID: UUID
    var remoteProfile: UserProfile
    var status: ConnectionRequestStatus
    let createdAt: Date
    let expiresAt: Date
    var updatedAt: Date
    var respondedAt: Date?
    var retryCount: Int
    var lastAttemptAt: Date?

    init(id: UUID = UUID(), senderID: UUID, recipientID: UUID,
         remoteProfile: UserProfile, status: ConnectionRequestStatus = .sending,
         createdAt: Date = .now, expiresAt: Date? = nil, updatedAt: Date? = nil,
         respondedAt: Date? = nil, retryCount: Int = 0, lastAttemptAt: Date? = nil) {
        self.id = id
        self.senderID = senderID
        self.recipientID = recipientID
        self.remoteProfile = remoteProfile
        self.status = status
        self.createdAt = createdAt
        self.expiresAt = expiresAt ?? createdAt.addingTimeInterval(24 * 60 * 60)
        self.updatedAt = updatedAt ?? createdAt
        self.respondedAt = respondedAt
        self.retryCount = max(0, retryCount)
        self.lastAttemptAt = lastAttemptAt
    }
    var isExpired: Bool { isExpired(at: .now) }
    func isExpired(at date: Date) -> Bool { date >= expiresAt }
    func effectiveStatus(at date: Date = .now) -> ConnectionRequestStatus {
        status.isTerminal ? status : (isExpired(at: date) ? .expired : status)
    }
    func involves(profileID: UUID) -> Bool { senderID == profileID || recipientID == profileID }
    func direction(for profileID: UUID) -> ConnectionRequestDirection? {
        guard senderID != recipientID else { return nil }
        if senderID == profileID { return .outgoing }
        if recipientID == profileID { return .incoming }
        return nil
    }
    func otherProfileID(for profileID: UUID) -> UUID? {
        switch direction(for: profileID) {
        case .outgoing: recipientID
        case .incoming: senderID
        case nil: nil
        }
    }
    func isValid(for profileID: UUID) -> Bool {
        guard let otherID = otherProfileID(for: profileID) else { return false }
        return remoteProfile.id == otherID && remoteProfile.isValid &&
            expiresAt > createdAt && updatedAt >= createdAt && retryCount >= 0
    }
    func canRespond(by profileID: UUID, at date: Date = .now) -> Bool {
        isValid(for: profileID) && direction(for: profileID) == .incoming && effectiveStatus(at: date).canRespond
    }
    func canCancel(by profileID: UUID, at date: Date = .now) -> Bool {
        isValid(for: profileID) && direction(for: profileID) == .outgoing && effectiveStatus(at: date).canCancel
    }
    func canRetry(by profileID: UUID, at date: Date = .now) -> Bool {
        isValid(for: profileID) && direction(for: profileID) == .outgoing && effectiveStatus(at: date).canRetry
    }
}
