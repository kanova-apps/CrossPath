import Foundation

@MainActor final class BluetoothPeerRegistry {
    private var associations: [BluetoothPeerSessionID: BluetoothPeerAssociation] = [:]
    var count: Int { associations.count }
    @discardableResult
    func associate(sessionID: BluetoothPeerSessionID, profileID: UUID, localProfileID: UUID,
                   supportsConnectionMessages: Bool = false, at date: Date = .now) -> Bool {
        guard profileID != localProfileID else { return false }
        if var existing = associations[sessionID] {
            guard existing.profileID == profileID else { return false }
            existing.lastSeenAt = date
            existing.supportsConnectionMessages = supportsConnectionMessages
            associations[sessionID] = existing
            return true
        }
        guard count < 128 else { return false }
        associations[sessionID] = BluetoothPeerAssociation(sessionID: sessionID, profileID: profileID,
            associatedAt: date, supportsConnectionMessages: supportsConnectionMessages)
        return true
    }
    func association(for sessionID: BluetoothPeerSessionID) -> BluetoothPeerAssociation? { associations[sessionID] }
    func profileID(for sessionID: BluetoothPeerSessionID) -> UUID? { associations[sessionID]?.profileID }
    func sessions(for profileID: UUID) -> [BluetoothPeerAssociation] { associations.values.filter { $0.profileID == profileID } }
    func availableSessions(for profileID: UUID) -> [BluetoothPeerAssociation] {
        sessions(for: profileID).filter { $0.supportsConnectionMessages }.sorted {
            if $0.lastSeenAt != $1.lastSeenAt { return $0.lastSeenAt > $1.lastSeenAt }
            return $0.sessionID.transportID.uuidString < $1.sessionID.transportID.uuidString
        }
    }
    func updateCapability(for sessionID: BluetoothPeerSessionID, supportsConnectionMessages: Bool) {
        associations[sessionID]?.supportsConnectionMessages = supportsConnectionMessages
    }
    func touch(_ sessionID: BluetoothPeerSessionID, at date: Date = .now) { associations[sessionID]?.lastSeenAt = date }
    func validate(_ message: ConnectionMessage, from sessionID: BluetoothPeerSessionID,
                  localProfileID: UUID, at date: Date = .now) throws -> ReceivedConnectionMessage {
        guard message.isValid, message.isAddressed(to: localProfileID), !message.isExpired(at: date) else {
            throw ConnectionTransportError.invalidMessage
        }
        guard let association = associations[sessionID], association.profileID == message.senderID else {
            throw ConnectionTransportError.identityMismatch
        }
        guard association.supportsConnectionMessages else { throw ConnectionTransportError.characteristicUnavailable }
        touch(sessionID, at: date)
        return ReceivedConnectionMessage(message: message, peerProfileID: association.profileID, receivedAt: date)
    }
    func remove(_ sessionID: BluetoothPeerSessionID) { associations.removeValue(forKey: sessionID) }
    func removeProfile(_ profileID: UUID) { associations = associations.filter { $0.value.profileID != profileID } }
    func prune(at date: Date = .now) { associations = associations.filter { date.timeIntervalSince($0.value.lastSeenAt) < 45 } }
    func reset() { associations.removeAll() }
}
