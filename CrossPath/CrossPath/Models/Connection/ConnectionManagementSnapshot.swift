import Foundation

/// Local queue state, not proof of remote acceptance.
nonisolated enum ConnectionDecisionDeliveryState: Equatable, Sendable {
    case queued
    case awaitingAcknowledgment
    case retryAvailable
    case acknowledged
    case unconfirmedOrCompleted
}

nonisolated struct ConnectionManagementSnapshot: Equatable, Sendable {
    let incoming: [ConnectionRequest]
    let sent: [ConnectionRequest]
    let history: [ConnectionRequest]
    let connected: [Connection]
    let decisionDelivery: [UUID: ConnectionDecisionDeliveryState]

    static let empty = Self(incoming: [], sent: [], history: [], connected: [], decisionDelivery: [:])

    init(incoming: [ConnectionRequest], sent: [ConnectionRequest], history: [ConnectionRequest], connected: [Connection], decisionDelivery: [UUID: ConnectionDecisionDeliveryState]) {
        self.incoming = incoming
        self.sent = sent
        self.history = history
        self.connected = connected
        self.decisionDelivery = decisionDelivery
    }

    init(state: ConnectionStorageState, blockedIDs: Set<UUID> = [], at date: Date = .now) {
        let visible = state.requests.filter { !blockedIDs.contains($0.remoteProfile.id) }.map { request in
            var copy = request
            copy.status = request.effectiveStatus(at: date)
            return copy
        }.sorted {
            if $0.createdAt != $1.createdAt { return $0.createdAt > $1.createdAt }
            return $0.id.uuidString < $1.id.uuidString
        }
        incoming = visible.filter { $0.recipientID == state.localProfileID && $0.status == .pending }
        sent = visible.filter { $0.senderID == state.localProfileID && !$0.status.isTerminal }
        history = visible.filter { $0.status.isTerminal }
        connected = state.connections.filter { !blockedIDs.contains($0.remoteProfileID) }.sorted {
            if $0.connectedAt != $1.connectedAt { return $0.connectedAt > $1.connectedAt }
            return $0.remoteProfileID.uuidString < $1.remoteProfileID.uuidString
        }
        var delivery: [UUID: ConnectionDecisionDeliveryState] = [:]
        for request in visible {
            let localDecision = (request.recipientID == state.localProfileID && [.accepted, .declined].contains(request.status)) || (request.senderID == state.localProfileID && request.status == .cancelled)
            guard localDecision else { continue }
            guard let item = state.pendingMessages.first(where: { $0.message.requestID == request.id && [.accept, .decline, .cancel].contains($0.message.type) }), !item.isExpired(at: date) else {
                let expected: ConnectionMessageType = request.status == .accepted ? .accept : request.status == .declined ? .decline : .cancel
                delivery[request.id] = state.confirmedDecisions?[request.id] == expected ? .acknowledged : .unconfirmedOrCompleted
                continue
            }
            if item.hasExhaustedRetries && date >= item.nextAttemptAt { delivery[request.id] = .retryAvailable }
            else if item.attemptCount > 0 { delivery[request.id] = .awaitingAcknowledgment }
            else { delivery[request.id] = .queued }
        }
        decisionDelivery = delivery
    }
}
