import Foundation
import Combine
import XCTest
@testable import CrossPath

@MainActor private final class RegressionTransport: ConnectionTransportProtocol {
    let subject = PassthroughSubject<ReceivedConnectionMessage, Never>()
    var receivedConnectionMessagePublisher: AnyPublisher<ReceivedConnectionMessage, Never> { subject.eraseToAnyPublisher() }
    func canSendConnectionMessage(to profileID: UUID) -> Bool { true }
    func sendConnectionMessage(_ message: ConnectionMessage) async throws {}
}

nonisolated final class ConnectionSecurityRegressionTests: XCTestCase {
    @MainActor func testReplayAfterRestartAndAcceptance() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let local = UUID()
        var peer = UserProfile(); peer.name = "Peer"
        let store = try ConnectionPersistenceStore(localProfileID: local, directory: dir)
        let service = ConnectionRequestService(persistence: store, transport: RegressionTransport(), isBlocked: { _ in false }, resolveProfile: { _ in peer })
        let msg = ConnectionMessage(requestID: UUID(), type: .request, senderID: peer.id, recipientID: local, expiresAt: Date().addingTimeInterval(3600))
        let received = ReceivedConnectionMessage(message: msg, peerProfileID: peer.id)
        service.start(); defer { service.stop() }
        try service.receive(received)
        try service.acceptRequest(msg.requestID)
        service.stop()
        let reopened = try ConnectionPersistenceStore(localProfileID: local, directory: dir)
        let second = ConnectionRequestService(persistence: reopened, transport: RegressionTransport(), isBlocked: { _ in false }, resolveProfile: { _ in peer })
        second.start(); defer { second.stop() }
        try second.receive(received)
        XCTAssertEqual(reopened.state.connections.count, 1)
        XCTAssertEqual(reopened.state.requests.count, 1)
        XCTAssertEqual(reopened.state.processedMessages.count, 1)
        let changed = ConnectionMessage(id: msg.id, requestID: UUID(), type: .request, senderID: peer.id, recipientID: local, expiresAt: Date().addingTimeInterval(3600))
        XCTAssertThrowsError(try second.receive(.init(message: changed, peerProfileID: peer.id)))
    }
    @MainActor func testDecisionAcknowledgmentIsDurable() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let local = UUID()
        var peer = UserProfile(); peer.name = "Peer"
        let store = try ConnectionPersistenceStore(localProfileID: local, directory: dir)
        let service = ConnectionRequestService(persistence: store, transport: RegressionTransport(), isBlocked: { _ in false }, resolveProfile: { _ in peer })
        service.start(); defer { service.stop() }
        let msg = ConnectionMessage(requestID: UUID(), type: .request, senderID: peer.id, recipientID: local, expiresAt: Date().addingTimeInterval(3600))
        try service.receive(.init(message: msg, peerProfileID: peer.id))
        try service.acceptRequest(msg.requestID)
        let item = try XCTUnwrap(store.state.pendingMessages.first { $0.message.type == .accept })
        try store.transaction { state in
            let i = try XCTUnwrap(state.pendingMessages.firstIndex { $0.id == item.id })
            state.pendingMessages[i].recordAttempt(at: .now)
        }
        let ack = try XCTUnwrap(ConnectionMessage.acknowledgment(for: item.message))
        try service.receive(.init(message: ack, peerProfileID: peer.id))
        try service.receive(.init(message: ack, peerProfileID: peer.id))
        let reopened = try ConnectionPersistenceStore(localProfileID: local, directory: dir)
        XCTAssertEqual(reopened.state.confirmedDecisions?[msg.requestID], .accept)
        XCTAssertEqual(ConnectionManagementSnapshot(state: reopened.state).decisionDelivery[msg.requestID], .acknowledged)
    }
    
    @MainActor
    func testBlockingPurgesPendingWork() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)

        defer {
            try? FileManager.default.removeItem(at: dir)
        }

        var peer = UserProfile()
        peer.name = "Peer"

        let store = try ConnectionPersistenceStore(
            localProfileID: UUID(),
            directory: dir
        )

        let blockedState = BlockedState()

        let service = ConnectionRequestService(
            persistence: store,
            transport: RegressionTransport(),
            isBlocked: { _ in blockedState.isBlocked },
            resolveProfile: { _ in peer }
        )

        service.start()

        defer {
            service.stop()
        }

        let request = try service.sendRequest(to: peer)

        blockedState.isBlocked = true

        try service.enforceBlockedPeers()

        XCTAssertTrue(store.state.pendingMessages.isEmpty)

        XCTAssertEqual(
            store.state.requests.first?.status,
            .cancelled
        )

        XCTAssertEqual(
            service.relationship(with: peer.id),
            .blocked
        )

        XCTAssertThrowsError(
            try service.retryRequest(request.id)
        )
    }
}

@MainActor
private final class BlockedState {
    var isBlocked = false
}
