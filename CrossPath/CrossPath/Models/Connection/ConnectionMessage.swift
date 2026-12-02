import Foundation

nonisolated struct ConnectionMessage: Identifiable, Codable, Equatable, Sendable {
    static let currentVersion = 1
    let version: Int
    let id: UUID
    let requestID: UUID
    let type: ConnectionMessageType
    let senderID: UUID
    let recipientID: UUID
    let createdAt: Date
    let expiresAt: Date?
    let acknowledgedMessageID: UUID?

    enum CodingKeys: String, CodingKey {
        case version = "v", id = "i", requestID = "r", type = "t"
        case senderID = "s", recipientID = "d", createdAt = "c"
        case expiresAt = "e", acknowledgedMessageID = "a"
    }
    init(id: UUID = UUID(), requestID: UUID, type: ConnectionMessageType,
         senderID: UUID, recipientID: UUID, createdAt: Date = .now,
         expiresAt: Date? = nil, acknowledgedMessageID: UUID? = nil) {
        self.version = Self.currentVersion
        self.id = id
        self.requestID = requestID
        self.type = type
        self.senderID = senderID
        self.recipientID = recipientID
        self.createdAt = createdAt
        self.expiresAt = expiresAt
        self.acknowledgedMessageID = acknowledgedMessageID
    }
    var isValid: Bool {
        guard version == Self.currentVersion, senderID != recipientID else { return false }
        switch type {
        case .request:
            guard let expiresAt else { return false }
            return expiresAt > createdAt && acknowledgedMessageID == nil
        case .acknowledgment:
            return acknowledgedMessageID != nil && acknowledgedMessageID != id && expiresAt == nil
        case .accept, .decline, .cancel:
            return acknowledgedMessageID == nil && expiresAt == nil
        }
    }
    func isAddressed(to profileID: UUID) -> Bool { recipientID == profileID }
    func isExpired(at date: Date = .now) -> Bool {
        guard let expiresAt else { return false }
        return date >= expiresAt
    }
}

// MARK: - Message Factories
nonisolated extension ConnectionMessage {
    static func request(from request: ConnectionRequest) -> ConnectionMessage {
        ConnectionMessage(requestID: request.id, type: .request, senderID: request.senderID,
                          recipientID: request.recipientID, createdAt: request.createdAt, expiresAt: request.expiresAt)
    }
    static func acknowledgment(for message: ConnectionMessage) -> ConnectionMessage? {
        guard message.isValid, message.type.requiresAcknowledgment else { return nil }
        return ConnectionMessage(requestID: message.requestID, type: .acknowledgment,
                                 senderID: message.recipientID, recipientID: message.senderID,
                                 acknowledgedMessageID: message.id)
    }
    static func accept(request: ConnectionRequest) -> ConnectionMessage {
        ConnectionMessage(requestID: request.id, type: .accept, senderID: request.recipientID, recipientID: request.senderID)
    }
    static func decline(request: ConnectionRequest) -> ConnectionMessage {
        ConnectionMessage(requestID: request.id, type: .decline, senderID: request.recipientID, recipientID: request.senderID)
    }
    static func cancel(request: ConnectionRequest) -> ConnectionMessage {
        ConnectionMessage(requestID: request.id, type: .cancel, senderID: request.senderID, recipientID: request.recipientID)
    }
}
