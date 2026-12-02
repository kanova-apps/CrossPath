import Foundation

/// Transport-independent adapter. Only use with a link-bound, authenticated peer.
/// The BLE driver must serialize sends and invalidate on any failed delivery.
@MainActor final class SecureProfileChannel {
    enum Failure: Error { case wrongIdentity, invalidPacket }
    private let coordinator: SecureSessionCoordinator
    private let local: UUID
    private let codec = BluetoothProfileCodec()
    init(local: UUID, coordinator: SecureSessionCoordinator) {
        self.local = local; self.coordinator = coordinator
    }
    func sealProfile(_ profile: UserProfile, for peer: UUID) throws -> Data {
        guard profile.id == local else { throw Failure.wrongIdentity }
        return try coordinator.seal(codec.encode(profile), for: peer)
    }
    func openProfile(_ packet: Data, from peer: UUID) throws -> UserProfile {
        do {
            guard (36...548).contains(packet.count) else { throw Failure.invalidPacket }
            let profile = try codec.decode(coordinator.open(packet, from: peer))
            guard profile.id == peer else { throw Failure.wrongIdentity }
            return profile
        } catch { coordinator.invalidate(peer); throw error }
    }
    func disconnected(_ peer: UUID) { coordinator.invalidate(peer) }
}
