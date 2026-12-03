import Foundation

/// Wire model only. Authorization must also check the authenticated peer,
/// active connection and block policy before accepting a packet.
nonisolated struct BluetoothChatMessage: Identifiable, Codable, Equatable, Sendable {
    enum Kind: String, Codable, Sendable { case text = "t", acknowledgment = "a" }
    static let maximumTextBytes = 240
    static let maximumWireBytes = 511 // one byte reserved for encrypted domain marker
    let version: Int
    let id: UUID
    let requestID: UUID
    let senderID: UUID
    let recipientID: UUID
    let createdAt: Date
    let kind: Kind
    let text: String?
    let acknowledgedMessageID: UUID?

    enum CodingKeys: String, CodingKey {
        case version = "v", id = "i", requestID = "r", senderID = "s", recipientID = "d"
        case createdAt = "c", kind = "k", text = "t", acknowledgedMessageID = "a"
    }

    init(id: UUID = UUID(), requestID: UUID, senderID: UUID, recipientID: UUID,
         createdAt: Date = .now, kind: Kind = .text, text: String? = nil,
         acknowledgedMessageID: UUID? = nil) {
        self.version = 1
        self.id = id
        self.requestID = requestID
        self.senderID = senderID
        self.recipientID = recipientID
        self.createdAt = createdAt
        self.kind = kind
        self.text = text
        self.acknowledgedMessageID = acknowledgedMessageID
    }

    var isValid: Bool {
        guard version == 1, senderID != recipientID, createdAt.timeIntervalSinceReferenceDate.isFinite else { return false }
        switch kind {
        case .text:
            guard let text, acknowledgedMessageID == nil else { return false }
            return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && text.utf8.count <= Self.maximumTextBytes
        case .acknowledgment:
            return text == nil && acknowledgedMessageID != nil && acknowledgedMessageID != id
        }
    }

    func acknowledgment(at date: Date = .now) -> Self? {
        guard isValid, kind == .text else { return nil }
        return Self(requestID: requestID, senderID: recipientID, recipientID: senderID,
                    createdAt: date, kind: .acknowledgment, acknowledgedMessageID: id)
    }

    func matchesAcknowledgment(_ original: Self) -> Bool {
        isValid && original.isValid && kind == .acknowledgment && original.kind == .text &&
        acknowledgedMessageID == original.id && requestID == original.requestID &&
        senderID == original.recipientID && recipientID == original.senderID
    }

    func encode() throws -> Data {
        guard isValid else { throw CocoaError(.coderInvalidValue) }
        if let text, !ContentModerationService.allows(text) { throw ContentModerationError.objectionableContent }
        let data = try JSONEncoder().encode(self)
        guard data.count <= Self.maximumWireBytes else { throw CocoaError(.coderInvalidValue) }
        return data
    }

    static func decode(_ data: Data) throws -> Self {
        guard data.count <= maximumWireBytes else { throw CocoaError(.coderInvalidValue) }
        let message = try JSONDecoder().decode(Self.self, from: data)
        guard message.isValid else { throw CocoaError(.coderInvalidValue) }
        if let text = message.text, !ContentModerationService.allows(text) { throw ContentModerationError.objectionableContent }
        return message
    }
}
