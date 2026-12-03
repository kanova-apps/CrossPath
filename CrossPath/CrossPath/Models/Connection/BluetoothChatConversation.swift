import Foundation

nonisolated enum BluetoothChatDeliveryStatus: String, Codable, Sendable {
    case queued, awaitingAcknowledgment, delivered, failed, received
}

nonisolated struct BluetoothChatEntry: Identifiable, Codable, Equatable, Sendable {
    let message: BluetoothChatMessage
    var status: BluetoothChatDeliveryStatus
    var id: UUID { message.id }
}

/// Local conversation identity is scoped to a particular accepted request.
nonisolated struct BluetoothChatConversation: Identifiable, Codable, Equatable, Sendable {
    let localProfileID: UUID
    let remoteProfileID: UUID
    let requestID: UUID
    var id: UUID { requestID }

    init(connection: Connection) {
        localProfileID = connection.localProfileID
        remoteProfileID = connection.remoteProfileID
        requestID = connection.requestID
    }

    func contains(_ message: BluetoothChatMessage) -> Bool {
        message.isValid && message.requestID == requestID && localProfileID != remoteProfileID &&
        ((message.senderID == localProfileID && message.recipientID == remoteProfileID) ||
         (message.senderID == remoteProfileID && message.recipientID == localProfileID))
    }
}
