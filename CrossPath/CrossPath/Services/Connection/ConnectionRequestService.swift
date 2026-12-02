import Foundation
import Combine

@MainActor
final class ConnectionRequestService: ObservableObject, ConnectionRequestServiceProtocol {
    @Published private(set) var managementSnapshot: ConnectionManagementSnapshot = .empty
    @Published private(set) var requests: [ConnectionRequest] = []
    @Published private(set) var connections: [Connection] = []
    @Published private(set) var pendingDeliveryCount = 0
    @Published private(set) var errorMessage: String?
    @Published private(set) var isRunning = false

    private let persistence: ConnectionPersistenceStore
    private let transport: any ConnectionTransportProtocol
    private let isBlocked: @MainActor (UUID) -> Bool
    private let resolveProfile: @MainActor (UUID) -> UserProfile?
    private var incomingSubscription: AnyCancellable?
    private var deliveryTask: Task<Void, Never>?
    private var generation = UUID()
    private var localID: UUID { persistence.state.localProfileID }

    init(persistence: ConnectionPersistenceStore,
         transport: any ConnectionTransportProtocol,
         isBlocked: @escaping @MainActor (UUID) -> Bool,
         resolveProfile: @escaping @MainActor (UUID) -> UserProfile?) {
        self.persistence = persistence
        self.transport = transport
        self.isBlocked = isBlocked
        self.resolveProfile = resolveProfile
        publishState()
    }

    var managementSnapshotPublisher: AnyPublisher<ConnectionManagementSnapshot, Never> {
        $managementSnapshot.eraseToAnyPublisher()
    }
    func refreshManagementSnapshot() {
        let state = persistence.state
        let ids = Set(state.requests.map { $0.remoteProfile.id } + state.connections.map(\.remoteProfileID))
        let snapshot = ConnectionManagementSnapshot(state: state, blockedIDs: Set(ids.filter { isBlocked($0) }))
        if snapshot != managementSnapshot { managementSnapshot = snapshot }
    }

    var requestsPublisher: AnyPublisher<[ConnectionRequest], Never> {
        $requests.eraseToAnyPublisher()
    }
    var connectionsPublisher: AnyPublisher<[Connection], Never> {
        $connections.eraseToAnyPublisher()
    }
    var incomingRequests: [ConnectionRequest] {
        requests.filter { $0.direction(for: localID) == .incoming }
    }
    var outgoingRequests: [ConnectionRequest] {
        requests.filter { $0.direction(for: localID) == .outgoing }
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        generation = UUID()
        let token = generation
        incomingSubscription = transport.receivedConnectionMessagePublisher
            .sink { [weak self] received in
                // Transport publishes on MainActor; hop explicitly for isolation.
                Task { @MainActor [weak self] in
                    guard let self, self.isRunning, self.generation == token else { return }
                    do { try self.receive(received) }
                    catch { self.errorMessage = error.localizedDescription }
                }
            }
        deliveryTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard self?.isRunning == true, self?.generation == token else { return }
                await self?.processDeliveryOnce()
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
            }
        }
        publishState()
    }
    func stop() {
        isRunning = false
        generation = UUID()
        deliveryTask?.cancel()
        deliveryTask = nil
        incomingSubscription?.cancel()
        incomingSubscription = nil
    }

    // Returns true for a newly persisted request or an exact, previously
    // persisted duplicate. Other command types are handled in later steps.
    @discardableResult
    func receiveRequest(_ received: ReceivedConnectionMessage) throws -> Bool {
        let message = received.message
        guard isRunning else { throw ConnectionRequestError.serviceInactive }
        guard message.type == .request else { return false }
        let now = Date()
        guard received.hasMatchingSender else { throw ConnectionRequestError.identityMismatch }
        guard message.isValid, message.isAddressed(to: localID),
              let expiresAt = message.expiresAt,
              message.createdAt.timeIntervalSince(now) <= 120,
              now.timeIntervalSince(message.createdAt) < ConnectionPolicy.requestExpiration,
              expiresAt.timeIntervalSince(message.createdAt) <= ConnectionPolicy.requestExpiration else {
            throw ConnectionRequestError.invalidMessage
        }
        guard expiresAt > now else { throw ConnectionRequestError.requestExpired }
        guard !isBlocked(message.senderID) else { throw ConnectionRequestError.profileBlocked }
        if let previous = persistence.state.processedMessages.first(where: { $0.id == message.id }) {
            guard previous == message else { throw ConnectionRequestError.invalidMessage }
            // Exact durable duplicates are acknowledged without reapplying effects.
            try commit { state in
                try enqueueAcknowledgment(for: message, in: &state, at: now)
            }
            return true
        }
        guard let profile = resolveProfile(message.senderID),
              profile.id == message.senderID, profile.isValid else {
            throw ConnectionRequestError.peerUnavailable
        }
        try commit { state in
            state.prune(at: now)
            guard !state.requests.contains(where: { $0.id == message.requestID }) else {
                throw ConnectionRequestError.requestAlreadyExists
            }
            guard !state.connections.contains(where: { $0.remoteProfileID == message.senderID }) else {
                throw ConnectionRequestError.alreadyConnected
            }
            let related = relatedRequests(message.senderID, in: state)
            // Resolve crossed requests by keeping the request from the lower profile UUID.
            let activeRelated = related.filter { !$0.effectiveStatus(at: now).isTerminal }
            if !activeRelated.isEmpty {
                guard message.senderID.uuidString < localID.uuidString,
                      activeRelated.allSatisfy({ $0.senderID == localID && [.sending, .pending, .failed].contains($0.status) }) else {
                    throw ConnectionRequestError.requestAlreadyExists
                }
                let superseded = Set(activeRelated.map(\.id))
                for index in state.requests.indices where superseded.contains(state.requests[index].id) {
                    state.requests[index].status = .cancelled
                    state.requests[index].updatedAt = max(now, state.requests[index].updatedAt)
                }
                state.pendingMessages.removeAll { superseded.contains($0.message.requestID) }
            }
            guard !related.contains(where: {
                $0.direction(for: localID) == .incoming && $0.status == .declined &&
                now.timeIntervalSince($0.respondedAt ?? $0.updatedAt) < ConnectionPolicy.declinedRequestCooldown
            }) else { throw ConnectionRequestError.cooldownActive }
            let active = state.requests.filter {
                $0.direction(for: localID) == .incoming && $0.effectiveStatus(at: now).isActive
            }.count
            guard active < ConnectionPolicy.maximumPendingIncomingRequests,
                  state.requests.count < ConnectionPolicy.maximumStoredRequests,
                  state.processedMessages.count < ConnectionPolicy.maximumProcessedMessages else {
                throw ConnectionRequestError.incomingLimitReached
            }
            state.requests.append(ConnectionRequest(
                id: message.requestID, senderID: message.senderID,
                recipientID: localID, remoteProfile: profile, status: .pending,
                createdAt: message.createdAt, expiresAt: expiresAt,
                updatedAt: max(now, message.createdAt)))
            state.processedMessages.append(message)
            try enqueueAcknowledgment(for: message, in: &state, at: now)
        }
        errorMessage = nil
        return true
    }

    // Dispatch request, decision and acknowledgment commands.
    func receive(_ received: ReceivedConnectionMessage) throws {
        guard isRunning else { throw ConnectionRequestError.serviceInactive }
        switch received.message.type {
        case .request: _ = try receiveRequest(received)
        case .acknowledgment: try receiveAcknowledgment(received)
        case .accept, .decline, .cancel: try receiveDecision(received)
        }
    }

    private func recordProcessed(_ message: ConnectionMessage, in state: inout ConnectionStorageState, at now: Date) throws {
        state.processedMessages.removeAll { now.timeIntervalSince($0.createdAt) >= ConnectionPolicy.processedMessageRetentionInterval }
        guard state.processedMessages.count < ConnectionPolicy.maximumProcessedMessages else { throw ConnectionRequestError.incomingLimitReached }
        state.processedMessages.append(message)
    }

    private func enqueueAcknowledgment(for message: ConnectionMessage,
                                       in state: inout ConnectionStorageState, at now: Date) throws {
        if state.pendingMessages.contains(where: {
            $0.message.type == .acknowledgment && $0.message.acknowledgedMessageID == message.id
        }) { return }
        guard state.pendingMessages.count < ConnectionPolicy.maximumQueuedMessages,
              let ack = ConnectionMessage.acknowledgment(for: message),
              (message.expiresAt ?? now.addingTimeInterval(ConnectionPolicy.requestExpiration)) > now else {
            throw ConnectionRequestError.deliveryQueueFull
        }
        state.pendingMessages.append(PendingConnectionMessage(message: ack, queuedAt: now, expiresAt: message.expiresAt ?? now.addingTimeInterval(ConnectionPolicy.requestExpiration)))
    }

    private func receiveAcknowledgment(_ received: ReceivedConnectionMessage) throws {
        let ack = received.message
        let now = Date()
        guard received.hasMatchingSender, ack.isValid, ack.isAddressed(to: localID),
              !isBlocked(ack.senderID), ack.createdAt.timeIntervalSince(now) <= 120,
              now.timeIntervalSince(ack.createdAt) < ConnectionPolicy.requestExpiration,
              let acknowledgedID = ack.acknowledgedMessageID else { throw ConnectionRequestError.invalidMessage }
        if let previous = persistence.state.processedMessages.first(where: { $0.id == ack.id }) {
            guard previous == ack else { throw ConnectionRequestError.invalidMessage }
            return
        }
        guard let queued = persistence.state.pendingMessages.first(where: { $0.id == acknowledgedID }) else { return }
        guard queued.message.type.requiresAcknowledgment, queued.message.requestID == ack.requestID,
              queued.message.recipientID == ack.senderID, queued.attemptCount > 0,
              !queued.isExpired(at: now) else { throw ConnectionRequestError.invalidMessage }
        if queued.message.type != .request {
            try commit { state in
                try recordProcessed(ack, in: &state, at: now)
                var confirmed = state.confirmedDecisions ?? [:]
                confirmed[ack.requestID] = queued.message.type
                state.confirmedDecisions = confirmed
                state.pendingMessages.removeAll { $0.id == acknowledgedID }
            }
            return
        }
        try commit { state in
            guard let index = state.requests.firstIndex(where: { $0.id == ack.requestID }),
                  state.requests[index].senderID == localID,
                  state.requests[index].recipientID == ack.senderID,
                  !state.requests[index].isExpired(at: now),
                  [.sending, .failed, .pending].contains(state.requests[index].status) else {
                throw ConnectionRequestError.invalidRequestState
            }
            try recordProcessed(ack, in: &state, at: now)
            state.requests[index].status = .pending
            state.requests[index].updatedAt = max(now, state.requests[index].updatedAt)
            state.pendingMessages.removeAll { $0.id == acknowledgedID }
        }
    }

    // Decisions are durable local actions; delivery remains separately observable.
    func acceptRequest(_ requestID: UUID) throws { try decide(requestID, type: .accept) }
    func declineRequest(_ requestID: UUID) throws { try decide(requestID, type: .decline) }
    func cancelRequest(_ requestID: UUID) throws { try decide(requestID, type: .cancel) }

    func retryDecisionDelivery(_ requestID: UUID) throws {
        guard isRunning else { throw ConnectionRequestError.serviceInactive }
        let now = Date()
        try commit { state in
            guard let index = state.pendingMessages.firstIndex(where: { $0.message.requestID == requestID && [.accept, .decline, .cancel].contains($0.message.type) }) else { throw ConnectionRequestError.requestNotFound }
            let item = state.pendingMessages[index]
            guard !item.isExpired(at: now), item.hasExhaustedRetries, now >= item.nextAttemptAt, !isBlocked(item.message.recipientID) else { throw ConnectionRequestError.invalidRequestState }
            state.pendingMessages[index] = PendingConnectionMessage(message: item.message, queuedAt: now, expiresAt: item.expiresAt)
        }
    }

    private func decide(_ id: UUID, type: ConnectionMessageType) throws {
        guard isRunning else { throw ConnectionRequestError.serviceInactive }
        let now = Date()
        try commit { state in
            guard let index = state.requests.firstIndex(where: { $0.id == id }) else { throw ConnectionRequestError.requestNotFound }
            let request = state.requests[index]
            guard !request.isExpired(at: now) else { throw ConnectionRequestError.requestExpired }
            guard !isBlocked(request.remoteProfile.id) else { throw ConnectionRequestError.profileBlocked }
            guard type == .cancel ? request.canCancel(by: localID, at: now) : request.canRespond(by: localID, at: now) else { throw ConnectionRequestError.invalidRequestState }
            let message: ConnectionMessage
            switch type {
            case .accept: message = .accept(request: request)
            case .decline: message = .decline(request: request)
            case .cancel: message = .cancel(request: request)
            default: throw ConnectionRequestError.invalidMessage
            }
            state.pendingMessages.removeAll { $0.message.requestID == id && $0.message.type == .request }
            try applyDecision(type, index: index, state: &state, at: now)
            do {
                guard state.pendingMessages.count < ConnectionPolicy.maximumQueuedMessages else { throw ConnectionRequestError.deliveryQueueFull }
                state.pendingMessages.append(PendingConnectionMessage(message: message, queuedAt: now, expiresAt: now.addingTimeInterval(ConnectionPolicy.requestExpiration)))
            }
        }
        errorMessage = nil
    }

    private func applyDecision(_ type: ConnectionMessageType, index: Int, state: inout ConnectionStorageState, at now: Date) throws {
        let request = state.requests[index]
        switch type {
        case .accept:
            if !state.connections.contains(where: { $0.remoteProfileID == request.remoteProfile.id }) {
                guard state.connections.count < ConnectionPolicy.maximumStoredConnections else { throw ConnectionRequestError.invalidRequestState }
                state.connections.append(Connection(localProfileID: localID, requestID: request.id, profile: request.remoteProfile, connectedAt: now))
            }
            state.requests[index].status = .accepted
        case .decline: state.requests[index].status = .declined
        case .cancel: state.requests[index].status = .cancelled
        default: throw ConnectionRequestError.invalidMessage
        }
        state.requests[index].updatedAt = max(now, request.updatedAt)
        state.requests[index].respondedAt = now
    }

    private func receiveDecision(_ received: ReceivedConnectionMessage) throws {
        let message = received.message
        let now = Date()
        guard received.hasMatchingSender, message.isValid, message.isAddressed(to: localID),
              message.createdAt.timeIntervalSince(now) <= 120,
              now.timeIntervalSince(message.createdAt) < ConnectionPolicy.requestExpiration,
              !isBlocked(message.senderID) else { throw ConnectionRequestError.invalidMessage }
        try commit { state in
            if let previous = state.processedMessages.first(where: { $0.id == message.id }) {
                guard previous == message else { throw ConnectionRequestError.invalidMessage }
                try enqueueAcknowledgment(for: message, in: &state, at: now)
                return
            }
            guard let index = state.requests.firstIndex(where: { $0.id == message.requestID }) else { throw ConnectionRequestError.requestNotFound }
            let request = state.requests[index]
            guard request.otherProfileID(for: localID) == message.senderID else { throw ConnectionRequestError.identityMismatch }
            guard state.processedMessages.count < ConnectionPolicy.maximumProcessedMessages else { throw ConnectionRequestError.incomingLimitReached }
            if message.type == .cancel {
                guard request.recipientID == localID else { throw ConnectionRequestError.invalidRequestState }
                // Recipient decision wins if already made; cancellation is then a no-op.
                if request.status == .pending { try applyDecision(.cancel, index: index, state: &state, at: now) }
                else if !request.status.isTerminal { throw ConnectionRequestError.invalidRequestState }
            } else {
                guard request.senderID == localID, message.createdAt <= request.expiresAt else { throw ConnectionRequestError.invalidRequestState }
                guard [.sending, .pending, .failed, .cancelled, .expired].contains(request.status) else { throw ConnectionRequestError.invalidRequestState }
                try applyDecision(message.type, index: index, state: &state, at: now)
                state.pendingMessages.removeAll { $0.message.requestID == request.id && [.request, .cancel].contains($0.message.type) }
                state.confirmedDecisions?.removeValue(forKey: request.id)
            }
            state.processedMessages.append(message)
            try enqueueAcknowledgment(for: message, in: &state, at: now)
        }
    }

    // A single worker serializes writes. The transport owns its write timeout.
    // Blocking abandons outstanding local work, but retains replay and trust history.
    func enforceBlockedPeers() throws {
        let now = Date()
        var candidate = persistence.state
        candidate.pendingMessages.removeAll { isBlocked($0.message.recipientID) }
        for index in candidate.requests.indices where isBlocked(candidate.requests[index].remoteProfile.id) {
            if !candidate.requests[index].status.isTerminal {
                candidate.requests[index].status = .cancelled
                candidate.requests[index].updatedAt = max(now, candidate.requests[index].updatedAt)
            }
        }
        if candidate != persistence.state { try commit { $0 = candidate } }
        refreshManagementSnapshot()
    }

    private func processDeliveryOnce() async {
        let token = generation
        let now = Date()
        do {
            try enforceBlockedPeers()
            var candidate = persistence.state
            candidate.prune(at: now)
            candidate.pendingMessages.removeAll { item in
                item.isExpired(at: now) || (item.message.type == .acknowledgment && isBlocked(item.message.recipientID)) ||
                (item.message.type == .acknowledgment && item.hasExhaustedRetries && now >= item.nextAttemptAt)
            }
            for index in candidate.requests.indices {
                let request = candidate.requests[index]
                guard request.status == .sending, request.senderID == localID else { continue }
                let item = candidate.pendingMessages.first { $0.message.requestID == request.id && $0.message.type == .request }
                if isBlocked(request.recipientID) || item == nil || (item.map { $0.hasExhaustedRetries && now >= $0.nextAttemptAt } ?? false) {
                    candidate.requests[index].status = .failed
                    candidate.requests[index].updatedAt = max(now, request.updatedAt)
                }
            }
            if candidate != persistence.state { try commit { $0 = candidate } }
            refreshManagementSnapshot()
            guard let item = persistence.state.pendingMessages.filter({ item in
                item.canAttempt(at: now) && !isBlocked(item.message.recipientID) &&
                transport.canSendConnectionMessage(to: item.message.recipientID) &&
                (item.message.type != .request || (item.message.type == .request &&
                    persistence.state.requests.contains { request in request.id == item.message.requestID && request.status == .sending }))
            }).sorted(by: { $0.nextAttemptAt < $1.nextAttemptAt }).first else { return }
            try commit { state in
                guard let index = state.pendingMessages.firstIndex(where: { $0.id == item.id }) else { return }
                state.pendingMessages[index].recordAttempt(at: now)
                if item.message.type == .request, let r = state.requests.firstIndex(where: { $0.id == item.message.requestID }) {
                    state.requests[r].retryCount = max(0, state.pendingMessages[index].attemptCount - 1)
                    state.requests[r].lastAttemptAt = now
                    state.requests[r].updatedAt = max(now, state.requests[r].updatedAt)
                }
            }
            try await transport.sendConnectionMessage(item.message)
            guard isRunning, generation == token, !Task.isCancelled else { return }
            // ACKs are never acknowledged. Requests stay queued until application ACK.
            if item.message.type == .acknowledgment {
                try commit { $0.pendingMessages.removeAll { $0.id == item.id } }
            }
        } catch {
            guard isRunning, generation == token, !Task.isCancelled else { return }
            errorMessage = error.localizedDescription
        }
    }

    func relationship(with profileID: UUID) -> ConnectionRelationship {
        let now = Date()
        if profileID == localID { return .unavailable }
        if isBlocked(profileID) { return .blocked }
        if persistence.state.connections.contains(where: { $0.remoteProfileID == profileID }) { return .connected }
        let related = relatedRequests(profileID, in: persistence.state)
        if related.contains(where: { $0.direction(for: localID) == .incoming && $0.effectiveStatus(at: now) == .pending }) { return .incomingPending }
        if related.contains(where: { $0.effectiveStatus(at: now) == .sending }) { return .sending }
        if related.contains(where: { $0.effectiveStatus(at: now) == .pending }) { return .outgoingPending }
        if related.contains(where: { $0.direction(for: localID) == .outgoing && $0.effectiveStatus(at: now) == .failed }) { return .failed }
        if hasCooldown(related, at: now) { return .cooldown }
        return isRunning && transport.canSendConnectionMessage(to: profileID) ? .notConnected : .unavailable
    }

    @discardableResult
    func sendRequest(to profile: UserProfile) throws -> ConnectionRequest {
        do {
            let now = Date()
            try validatePeer(profile)
            let request = ConnectionRequest(senderID: localID, recipientID: profile.id,
                remoteProfile: profile, createdAt: now,
                expiresAt: now.addingTimeInterval(ConnectionPolicy.requestExpiration))
            let message = ConnectionMessage.request(from: request)
            try commit { state in
                state.prune(at: now)
                let related = relatedRequests(profile.id, in: state)
                guard !state.connections.contains(where: { $0.remoteProfileID == profile.id }) else { throw ConnectionRequestError.alreadyConnected }
                guard !related.contains(where: { !$0.effectiveStatus(at: now).isTerminal }) else { throw ConnectionRequestError.requestAlreadyExists }
                guard !hasCooldown(related, at: now) else { throw ConnectionRequestError.cooldownActive }
                try validateCapacity(state, at: now, addingRequest: true)
                state.requests.append(request)
                state.pendingMessages.append(PendingConnectionMessage(message: message, queuedAt: now))
            }
            errorMessage = nil
            return request
        } catch {
            errorMessage = error.localizedDescription
            throw error
        }
    }

    // Retry only a retained original message. Never generate a new message ID.
    func retryRequest(_ requestID: UUID) throws {
        do {
            let now = Date()
            guard let request = persistence.state.requests.first(where: { $0.id == requestID }) else { throw ConnectionRequestError.requestNotFound }
            try validatePeer(request.remoteProfile)
            guard !request.isExpired(at: now) else { throw ConnectionRequestError.requestExpired }
            guard request.canRetry(by: localID, at: now) else { throw ConnectionRequestError.invalidRequestState }
            try commit { state in
                guard let index = state.requests.firstIndex(where: { $0.id == requestID }),
                      let queueIndex = state.pendingMessages.firstIndex(where: { $0.message.requestID == requestID && $0.message.type == .request }) else { throw ConnectionRequestError.invalidRequestState }
                guard !state.connections.contains(where: { $0.remoteProfileID == request.recipientID }) else { throw ConnectionRequestError.alreadyConnected }
                guard !relatedRequests(request.recipientID, in: state).contains(where: { $0.id != requestID && !$0.effectiveStatus(at: now).isTerminal }) else { throw ConnectionRequestError.requestAlreadyExists }
                try validateCapacity(state, at: now, addingRequest: false)
                let original = state.pendingMessages[queueIndex].message
                state.pendingMessages[queueIndex] = PendingConnectionMessage(message: original, queuedAt: now, expiresAt: request.expiresAt)
                state.requests[index].status = .sending
                state.requests[index].updatedAt = max(now, request.updatedAt)
                state.requests[index].retryCount = 0
                state.requests[index].lastAttemptAt = nil
            }
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
            throw error
        }
    }

    private func validatePeer(_ profile: UserProfile) throws {
        guard isRunning else { throw ConnectionRequestError.serviceInactive }
        guard profile.isValid else { throw ConnectionRequestError.invalidProfile }
        guard profile.id != localID else { throw ConnectionRequestError.selfConnection }
        guard !isBlocked(profile.id) else { throw ConnectionRequestError.profileBlocked }
        guard transport.canSendConnectionMessage(to: profile.id) else { throw ConnectionRequestError.peerUnavailable }
    }
    private func relatedRequests(_ id: UUID, in state: ConnectionStorageState) -> [ConnectionRequest] {
        state.requests.filter { $0.otherProfileID(for: localID) == id }
    }
    private func hasCooldown(_ related: [ConnectionRequest], at now: Date) -> Bool {
        related.contains { $0.status == .declined && $0.direction(for: localID) == .outgoing && now.timeIntervalSince($0.respondedAt ?? $0.updatedAt) < ConnectionPolicy.declinedRequestCooldown }
    }
    private func validateCapacity(_ state: ConnectionStorageState, at now: Date, addingRequest: Bool) throws {
        let active = state.requests.filter { $0.direction(for: localID) == .outgoing && $0.effectiveStatus(at: now).isActive }.count
        guard active < ConnectionPolicy.maximumPendingOutgoingRequests else { throw ConnectionRequestError.outgoingLimitReached }
        if addingRequest {
            guard state.requests.count < ConnectionPolicy.maximumStoredRequests else { throw ConnectionRequestError.outgoingLimitReached }
            guard state.pendingMessages.count < ConnectionPolicy.maximumQueuedMessages else { throw ConnectionRequestError.deliveryQueueFull }
        }
    }
    private func commit(_ update: (inout ConnectionStorageState) throws -> Void) throws {
        do { try persistence.transaction(update) }
        catch let error as ConnectionRequestError { throw error }
        catch { throw ConnectionRequestError.persistenceFailed }
        publishState()
    }
    private func publishState() {
        requests = persistence.state.requests.sorted { $0.createdAt > $1.createdAt }
        connections = persistence.state.connections
        pendingDeliveryCount = persistence.state.pendingMessages.count
        refreshManagementSnapshot()
    }
}
