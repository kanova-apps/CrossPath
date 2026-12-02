import Foundation

nonisolated enum BluetoothPeerRole: String, Hashable, Sendable {
    case remotePeripheral, remoteCentral
}
nonisolated struct BluetoothPeerSessionID: Hashable, Sendable {
    let transportID: UUID
    let role: BluetoothPeerRole
}
nonisolated struct BluetoothPeerAssociation: Equatable, Sendable {
    let sessionID: BluetoothPeerSessionID
    let profileID: UUID
    let associatedAt: Date
    var lastSeenAt: Date
    var supportsConnectionMessages: Bool
    init(sessionID: BluetoothPeerSessionID, profileID: UUID,
         associatedAt: Date = .now, supportsConnectionMessages: Bool = false) {
        self.sessionID = sessionID
        self.profileID = profileID
        self.associatedAt = associatedAt
        self.lastSeenAt = associatedAt
        self.supportsConnectionMessages = supportsConnectionMessages
    }
}
