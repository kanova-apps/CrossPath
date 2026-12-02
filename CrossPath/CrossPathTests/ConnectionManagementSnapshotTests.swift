import Foundation
import XCTest
@testable import CrossPath

nonisolated final class ConnectionManagementSnapshotTests: XCTestCase {
    func testGroupingAndBlockedFiltering() {
        let local = UUID()
        let now = Date()
        let a = UserProfile(name: "A")
        let b = UserProfile(name: "B")
        var state = ConnectionStorageState(localProfileID: local)
        let incoming = ConnectionRequest(senderID: a.id, recipientID: local, remoteProfile: a, status: .pending, createdAt: now)
        let outgoing = ConnectionRequest(senderID: local, recipientID: b.id, remoteProfile: b, createdAt: now)
        state.requests = [incoming, outgoing]
        let snapshot = ConnectionManagementSnapshot(state: state, blockedIDs: [b.id], at: now)
        XCTAssertEqual(snapshot.incoming.map(\.id), [incoming.id])
        XCTAssertTrue(snapshot.sent.isEmpty)
    }
    func testExpiredRequestMovesToHistory() {
        let local = UUID()
        let now = Date()
        let peer = UserProfile(name: "Peer")
        var state = ConnectionStorageState(localProfileID: local)
        let request = ConnectionRequest(senderID: local, recipientID: peer.id, remoteProfile: peer, createdAt: now.addingTimeInterval(-100), expiresAt: now)
        state.requests = [request]
        let snapshot = ConnectionManagementSnapshot(state: state, at: now)
        XCTAssertTrue(snapshot.sent.isEmpty)
        XCTAssertEqual(snapshot.history.first?.status, .expired)
        XCTAssertEqual(state.requests.first?.status, .sending)
    }
    func testDecisionQueueIsNotConfirmation() {
        let local = UUID()
        let now = Date()
        let peer = UserProfile(name: "Peer")
        var state = ConnectionStorageState(localProfileID: local)
        let request = ConnectionRequest(senderID: peer.id, recipientID: local, remoteProfile: peer, status: .accepted, createdAt: now)
        state.requests = [request]
        state.connections = [Connection(localProfileID: local, requestID: request.id, profile: peer, connectedAt: now)]
        state.pendingMessages = [PendingConnectionMessage(message: .accept(request: request), queuedAt: now)]
        XCTAssertEqual(ConnectionManagementSnapshot(state: state, at: now).decisionDelivery[request.id], .queued)
        state.pendingMessages = []
        XCTAssertEqual(ConnectionManagementSnapshot(state: state, at: now).decisionDelivery[request.id], .unconfirmedOrCompleted)
    }
}
