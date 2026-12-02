import Foundation
import Combine
import XCTest
@testable import CrossPath

@MainActor
private final class DecisionTransport: ConnectionTransportProtocol {
    let subject = PassthroughSubject<ReceivedConnectionMessage, Never>()
    var receivedConnectionMessagePublisher: AnyPublisher<ReceivedConnectionMessage, Never> { subject.eraseToAnyPublisher() }
    func canSendConnectionMessage(to profileID: UUID) -> Bool { true }
    func sendConnectionMessage(_ message: ConnectionMessage) async throws {}
}

nonisolated final class ConnectionDecisionTests: XCTestCase {
    @MainActor func testAcceptPersistsConnectionAndResponse() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let local = UUID()
        var remote = UserProfile(); remote.name = "Remote"
        let store = try ConnectionPersistenceStore(localProfileID: local, directory: directory)
        let service = ConnectionRequestService(persistence: store, transport: DecisionTransport(), isBlocked: { _ in false }, resolveProfile: { _ in remote })
        service.start(); defer { service.stop() }
        let message = ConnectionMessage(requestID: UUID(), type: .request, senderID: remote.id, recipientID: local, expiresAt: Date().addingTimeInterval(3600))
        try service.receive(ReceivedConnectionMessage(message: message, peerProfileID: remote.id))
        try service.acceptRequest(message.requestID)
        XCTAssertEqual(store.state.requests.first?.status, .accepted)
        XCTAssertEqual(store.state.connections.first?.remoteProfileID, remote.id)
        XCTAssertTrue(store.state.pendingMessages.contains { $0.message.type == .accept })
        XCTAssertThrowsError(try service.declineRequest(message.requestID))
    }
    @MainActor func testRemoteDecisionAndDuplicate() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let local = UUID()
        var remote = UserProfile(); remote.name = "Remote"
        let store = try ConnectionPersistenceStore(localProfileID: local, directory: directory)
        let service = ConnectionRequestService(persistence: store, transport: DecisionTransport(), isBlocked: { _ in false }, resolveProfile: { _ in remote })
        service.start(); defer { service.stop() }
        let request = try service.sendRequest(to: remote)
        let decision = ConnectionMessage.accept(request: request)
        let received = ReceivedConnectionMessage(message: decision, peerProfileID: remote.id)
        try service.receive(received)
        try service.receive(received)
        XCTAssertEqual(store.state.connections.count, 1)
        XCTAssertEqual(store.state.requests.first?.status, .accepted)
        XCTAssertEqual(store.state.pendingMessages.count, 1)
        XCTAssertEqual(store.state.pendingMessages.first?.message.acknowledgedMessageID, decision.id)
    }
}
