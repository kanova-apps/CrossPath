import Foundation
import XCTest
@testable import CrossPath
import Combine

@MainActor
private final class TestConnectionTransport: ConnectionTransportProtocol {
    let subject = PassthroughSubject<ReceivedConnectionMessage, Never>()
    var receivedConnectionMessagePublisher: AnyPublisher<ReceivedConnectionMessage, Never> { subject.eraseToAnyPublisher() }
    var sent: [ConnectionMessage] = []
    var available = true
    var fails = false
    func canSendConnectionMessage(to profileID: UUID) -> Bool { available }
    func sendConnectionMessage(_ message: ConnectionMessage) async throws { if fails { throw ConnectionTransportError.peerUnavailable }; sent.append(message) }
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

nonisolated final class LocalConnectionTransportTests: XCTestCase {
    @MainActor func testWiFiOnlyAndBluetoothFallback() async throws {
        let bluetooth = TestConnectionTransport(), wifi = TestConnectionTransport()
        let transport = LocalConnectionTransport(bluetooth: bluetooth, wifi: wifi)
        let message = ConnectionMessage(requestID: UUID(), type: .request, senderID: UUID(), recipientID: UUID(), expiresAt: Date().addingTimeInterval(3600))
        bluetooth.available = false
        XCTAssertTrue(transport.canSendConnectionMessage(to: message.recipientID))
        try await transport.sendConnectionMessage(message)
        XCTAssertEqual(wifi.sent, [message])
        XCTAssertTrue(bluetooth.sent.isEmpty)
        bluetooth.available = true
        try await transport.sendConnectionMessage(message)
        XCTAssertEqual(bluetooth.sent, [message])
        bluetooth.fails = true
        try await transport.sendConnectionMessage(message)
        XCTAssertEqual(wifi.sent, [message, message])
        bluetooth.available = false; wifi.available = false
        XCTAssertFalse(transport.canSendConnectionMessage(to: message.recipientID))
    }
    @MainActor func testIncomingFromBothTransports() {
        let bluetooth = TestConnectionTransport(), wifi = TestConnectionTransport()
        let transport = LocalConnectionTransport(bluetooth: bluetooth, wifi: wifi)
        let message = ConnectionMessage(requestID: UUID(), type: .accept, senderID: UUID(), recipientID: UUID())
        let received = ReceivedConnectionMessage(message: message, peerProfileID: message.senderID)
        var count = 0
        let subscription = transport.receivedConnectionMessagePublisher.sink { _ in count += 1 }
        bluetooth.subject.send(received); wifi.subject.send(received)
        XCTAssertEqual(count, 2)
        subscription.cancel()
    }
}
