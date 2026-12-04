import XCTest
@testable import CrossPath

final class BluetoothChatServiceTests: XCTestCase {
    @MainActor func testDeletingPeerPreservesOtherPeerRetryDeadline() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let local = UUID()
        var first = UserProfile(); first.name = "First"
        var second = UserProfile(); second.name = "Second"
        let a = Connection(localProfileID: local, requestID: UUID(), profile: first)
        let b = Connection(localProfileID: local, requestID: UUID(), profile: second)
        let store = try BluetoothChatStore(localProfileID: local, directory: root)
        var sent: [BluetoothChatMessage] = []
        let service = BluetoothChatService(localID: local, store: store, connections: { [a, b] },
            authorized: { _, _ in true }, ready: { _, _ in true },
            send: { sent.append($0) }, changed: {}, report: { _ in XCTFail("Unexpected delivery error") })
        _ = try service.enqueue("Hello", peer: b.remoteProfileID, request: b.requestID)
        service.tick()
        XCTAssertEqual(sent.count, 1)
        try service.deletePeer(a.remoteProfileID)
        service.tick()
        XCTAssertEqual(sent.count, 1, "Deleting another peer must not reset the retry deadline")
    }

    @MainActor func testDeliveryAndDuplicateAcknowledgment() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let local = UUID()
        var profile = UserProfile(); profile.name = "Peer"
        let c = Connection(localProfileID: local, requestID: UUID(), profile: profile)
        let store = try BluetoothChatStore(localProfileID: local, directory: root)
        var sent: [BluetoothChatMessage] = []
        var errors = 0
        var allowed = true
        let service = BluetoothChatService(localID: local, store: store, connections: { [c] },
            authorized: { peer, request in allowed && peer == c.remoteProfileID && request == c.requestID },
            ready: { _, _ in true }, send: { sent.append($0) }, changed: {}, report: { _ in errors += 1 })
        let id = try service.enqueue("Hello", peer: c.remoteProfileID, request: c.requestID)
        service.tick(); service.tick()
        XCTAssertEqual(sent.count, 1)
        XCTAssertEqual(service.entries(peer: c.remoteProfileID, request: c.requestID).first?.status, .awaitingAcknowledgment)
        let original = try XCTUnwrap(sent.first)
        service.receive(try XCTUnwrap(original.acknowledgment()), peer: c.remoteProfileID)
        XCTAssertEqual(service.entries(peer: c.remoteProfileID, request: c.requestID).first?.status, .delivered)
        XCTAssertEqual(original.id, id)
        let incoming = BluetoothChatMessage(requestID: c.requestID, senderID: c.remoteProfileID, recipientID: local, text: "Hi")
        service.receive(incoming, peer: c.remoteProfileID); service.receive(incoming, peer: c.remoteProfileID)
        XCTAssertEqual(sent.count, 3)
        XCTAssertEqual(service.entries(peer: c.remoteProfileID, request: c.requestID).count, 2)
        allowed = false
        service.receive(incoming, peer: c.remoteProfileID)
        XCTAssertEqual(sent.count, 3)
        XCTAssertThrowsError(try service.enqueue("Blocked", peer: c.remoteProfileID, request: c.requestID))
        XCTAssertEqual(errors, 0)
    }
}
