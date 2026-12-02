import Foundation
import XCTest
import Combine
@testable import CrossPath

@MainActor private final class StabilizationTransport: ConnectionTransportProtocol {
    let subject = PassthroughSubject<ReceivedConnectionMessage, Never>()
    var receivedConnectionMessagePublisher: AnyPublisher<ReceivedConnectionMessage, Never> { subject.eraseToAnyPublisher() }
    func canSendConnectionMessage(to profileID: UUID) -> Bool { true }
    func sendConnectionMessage(_ message: ConnectionMessage) async throws {}
}

nonisolated final class ConnectionStabilizationTests: XCTestCase {
    @MainActor func testCrossedRequestsPreferLowerSender() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let local = UUID(uuidString: "FFFFFFFF-FFFF-FFFF-FFFF-FFFFFFFFFFFF")!
        var remote = UserProfile()
        remote.id = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        remote.name = "Remote"
        let store = try ConnectionPersistenceStore(localProfileID: local, directory: directory)
        let service = ConnectionRequestService(persistence: store, transport: StabilizationTransport(), isBlocked: { _ in false }, resolveProfile: { _ in remote })
        service.start()
        defer { service.stop() }
        let outgoing = try service.sendRequest(to: remote)
        let incoming = ConnectionMessage(requestID: UUID(), type: .request, senderID: remote.id, recipientID: local, expiresAt: Date().addingTimeInterval(3600))
        try service.receive(ReceivedConnectionMessage(message: incoming, peerProfileID: remote.id))
        XCTAssertEqual(store.state.requests.first { $0.id == outgoing.id }?.status, .cancelled)
        XCTAssertEqual(store.state.requests.first { $0.id == incoming.requestID }?.status, .pending)
        XCTAssertEqual(store.state.pendingMessages.count, 1)
        XCTAssertEqual(store.state.pendingMessages.first?.message.type, .acknowledgment)
    }
}
