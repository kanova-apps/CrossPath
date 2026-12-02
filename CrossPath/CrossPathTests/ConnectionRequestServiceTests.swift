import Foundation
import XCTest
@testable import CrossPath
import Combine

@MainActor
private final class TestConnectionTransport: ConnectionTransportProtocol {
    let subject = PassthroughSubject<ReceivedConnectionMessage, Never>()
    var receivedConnectionMessagePublisher: AnyPublisher<ReceivedConnectionMessage, Never> { subject.eraseToAnyPublisher() }
    var sent: [ConnectionMessage] = []
    func canSendConnectionMessage(to profileID: UUID) -> Bool { true }
    func sendConnectionMessage(_ message: ConnectionMessage) async throws { sent.append(message) }
}

nonisolated final class ConnectionRequestServiceTests: XCTestCase {
    @MainActor func testIncomingDuplicateAndDurableACK() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let local = UUID()
        var remote = UserProfile()
        remote.name = "Remote"
        let store = try ConnectionPersistenceStore(localProfileID: local, directory: directory)
        let transport = TestConnectionTransport()
        let service = ConnectionRequestService(persistence: store, transport: transport, isBlocked: { _ in false }, resolveProfile: { $0 == remote.id ? remote : nil })
        service.start()
        defer { service.stop() }
        let message = ConnectionMessage(requestID: UUID(), type: .request, senderID: remote.id, recipientID: local, expiresAt: Date().addingTimeInterval(3600))
        let received = ReceivedConnectionMessage(message: message, peerProfileID: remote.id)
        try service.receive(received)
        try service.receive(received)
        XCTAssertEqual(store.state.requests.count, 1)
        XCTAssertEqual(store.state.processedMessages.count, 1)
        XCTAssertEqual(store.state.pendingMessages.count, 1)
        XCTAssertEqual(store.state.pendingMessages.first?.message.acknowledgedMessageID, message.id)
        let reopened = try ConnectionPersistenceStore(localProfileID: local, directory: directory)
        XCTAssertEqual(reopened.state, store.state)
    }

    @MainActor func testOutgoingDuplicateAndWrongACK() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let local = UUID()
        var remote = UserProfile()
        remote.name = "Remote"
        let store = try ConnectionPersistenceStore(localProfileID: local, directory: directory)
        let service = ConnectionRequestService(persistence: store, transport: TestConnectionTransport(), isBlocked: { _ in false }, resolveProfile: { _ in nil })
        service.start()
        defer { service.stop() }
        let request = try service.sendRequest(to: remote)
        XCTAssertThrowsError(try service.sendRequest(to: remote))
        let queued = try XCTUnwrap(store.state.pendingMessages.first)
        let ack = try XCTUnwrap(ConnectionMessage.acknowledgment(for: queued.message))
        XCTAssertThrowsError(try service.receive(ReceivedConnectionMessage(message: ack, peerProfileID: UUID())))
        XCTAssertEqual(store.state.requests.first?.id, request.id)
        XCTAssertEqual(store.state.requests.first?.status, .sending)
    }
}
