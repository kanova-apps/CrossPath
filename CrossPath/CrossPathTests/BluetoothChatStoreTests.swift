import XCTest
@testable import CrossPath

final class BluetoothChatStoreTests: XCTestCase {
    @MainActor func testPersistenceAndAcknowledgment() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let local = UUID()
        var profile = UserProfile()
        profile.name = "Peer"
        let conversation = BluetoothChatConversation(connection: Connection(localProfileID: local, requestID: UUID(), profile: profile))
        let message = BluetoothChatMessage(requestID: conversation.requestID, senderID: local, recipientID: profile.id, text: "Hello")
        let store = try BluetoothChatStore(localProfileID: local, directory: directory)
        XCTAssertTrue(try store.insert(message, in: conversation))
        XCTAssertFalse(try store.insert(message, in: conversation))
        try store.updateStatus(.awaitingAcknowledgment, messageID: message.id)
        try store.acknowledge(XCTUnwrap(message.acknowledgment()))
        let reopened = try BluetoothChatStore(localProfileID: local, directory: directory)
        XCTAssertEqual(reopened.entries(in: conversation).first?.status, .delivered)
        try reopened.deleteConversation(conversation)
        XCTAssertTrue(try BluetoothChatStore(localProfileID: local, directory: directory).entries(in: conversation).isEmpty)
    }

    @MainActor func testIncomingAndConflictingReplay() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let local = UUID()
        var profile = UserProfile()
        profile.name = "Peer"
        let conversation = BluetoothChatConversation(connection: Connection(localProfileID: local, requestID: UUID(), profile: profile))
        let store = try BluetoothChatStore(localProfileID: local, directory: directory)
        let message = BluetoothChatMessage(requestID: conversation.requestID, senderID: profile.id, recipientID: local, text: "Hi")
        XCTAssertTrue(try store.insert(message, in: conversation))
        XCTAssertEqual(store.entries(in: conversation).first?.status, .received)
        XCTAssertEqual(store.unreadCount(in: conversation), 1)
        try store.markRead(in: conversation)
        XCTAssertEqual(store.unreadCount(in: conversation), 0)
        let reopened = try BluetoothChatStore(localProfileID: local, directory: directory)
        XCTAssertEqual(reopened.unreadCount(in: conversation), 0)
        XCTAssertFalse(try reopened.insert(message, in: conversation))
        XCTAssertEqual(reopened.unreadCount(in: conversation), 0)
        let conflict = BluetoothChatMessage(id: message.id, requestID: conversation.requestID, senderID: profile.id, recipientID: local, text: "Changed")
        XCTAssertThrowsError(try store.insert(conflict, in: conversation))
        XCTAssertThrowsError(try store.updateStatus(.queued, messageID: message.id))
    }
    @MainActor func testDeletedMessageCannotReappearAfterRestart() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let local = UUID()
        var profile = UserProfile(); profile.name = "Peer"
        let c = BluetoothChatConversation(connection: Connection(localProfileID: local, requestID: UUID(), profile: profile))
        let m = BluetoothChatMessage(requestID: c.requestID, senderID: profile.id, recipientID: local, text: "Private")
        let store = try BluetoothChatStore(localProfileID: local, directory: directory)
        try store.insert(m, in: c)
        try store.deletePeer(profile.id)
        let reopened = try BluetoothChatStore(localProfileID: local, directory: directory)
        XCTAssertTrue(reopened.entries(in: c).isEmpty)
        XCTAssertThrowsError(try reopened.insert(m, in: c))
        XCTAssertEqual(reopened.unreadCount(in: c), 0)
    }
    @MainActor func testPendingDeliveryExcludesReceivedAndDelivered() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let local = UUID()
        var profile = UserProfile(); profile.name = "Peer"
        let c = BluetoothChatConversation(connection: Connection(localProfileID: local, requestID: UUID(), profile: profile))
        let store = try BluetoothChatStore(localProfileID: local, directory: directory)
        let outgoing = BluetoothChatMessage(requestID: c.requestID, senderID: local, recipientID: profile.id, text: "Hello")
        let incoming = BluetoothChatMessage(requestID: c.requestID, senderID: profile.id, recipientID: local, text: "Hi")
        try store.insert(outgoing, in: c)
        try store.insert(incoming, in: c)
        XCTAssertEqual(store.pendingDeliveryEntries().map(\.id), [outgoing.id])
        try store.updateStatus(.awaitingAcknowledgment, messageID: outgoing.id)
        XCTAssertEqual(store.pendingDeliveryEntries().map(\.id), [outgoing.id])
        try store.acknowledge(XCTUnwrap(outgoing.acknowledgment()))
        XCTAssertTrue(store.pendingDeliveryEntries().isEmpty)
    }
}
