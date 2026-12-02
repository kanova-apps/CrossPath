import Foundation

nonisolated struct ConnectionStorageState: Codable, Equatable, Sendable {
    static let currentVersion = 1
    let version: Int
    let localProfileID: UUID
    var requests: [ConnectionRequest] = []
    var connections: [Connection] = []
    var pendingMessages: [PendingConnectionMessage] = []
    // Full messages allow exact duplicate comparison, not merely UUID comparison.
    var processedMessages: [ConnectionMessage] = []
    // Optional for backward-compatible decoding of version 1 stores.
    var confirmedDecisions: [UUID: ConnectionMessageType]? = nil

    init(localProfileID: UUID) {
        version = Self.currentVersion
        self.localProfileID = localProfileID
    }

    var isValid: Bool {
        version == Self.currentVersion &&
        requests.count <= ConnectionPolicy.maximumStoredRequests &&
        connections.count <= ConnectionPolicy.maximumStoredConnections &&
        pendingMessages.count <= ConnectionPolicy.maximumQueuedMessages &&
        processedMessages.count <= ConnectionPolicy.maximumProcessedMessages &&
        Set(requests.map(\.id)).count == requests.count &&
        Set(connections.map(\.id)).count == connections.count &&
        Set(pendingMessages.map(\.id)).count == pendingMessages.count &&
        Set(processedMessages.map(\.id)).count == processedMessages.count &&
        requests.allSatisfy { $0.isValid(for: localProfileID) } &&
        connections.allSatisfy { $0.isValid && $0.localProfileID == localProfileID } &&
        pendingMessages.allSatisfy {
            $0.message.isValid && $0.message.senderID == localProfileID &&
            $0.attemptCount >= 0 && $0.attemptCount <= 1 + ConnectionPolicy.maximumDeliveryRetries &&
            $0.expiresAt > $0.queuedAt
        } &&
        (confirmedDecisions ?? [:]).allSatisfy { id, type in
            requests.contains { $0.id == id } && [.accept, .decline, .cancel].contains(type)
        } &&
        processedMessages.allSatisfy { $0.isValid && $0.recipientID == localProfileID }
    }

    mutating func prune(at date: Date = .now) {
        for index in requests.indices {
            if requests[index].effectiveStatus(at: date) == .expired && !requests[index].status.isTerminal {
                requests[index].status = .expired
                requests[index].updatedAt = max(date, requests[index].updatedAt)
            }
        }
        // Keep exhausted/expired queue entries until the service reconciles delivery state.
        let protectedIDs = Set(pendingMessages.map { $0.message.requestID } + connections.map(\.requestID))
        requests.removeAll {
            $0.status.isTerminal && !protectedIDs.contains($0.id) &&
            date.timeIntervalSince($0.updatedAt) >= ConnectionPolicy.requestRetentionInterval
        }
        confirmedDecisions = confirmedDecisions?.filter { entry in requests.contains { $0.id == entry.key } }
        // Replay retention is bounded; the service must also validate request state and message age.
        processedMessages.removeAll {
            date.timeIntervalSince($0.createdAt) >= ConnectionPolicy.processedMessageRetentionInterval
        }
    }
}
