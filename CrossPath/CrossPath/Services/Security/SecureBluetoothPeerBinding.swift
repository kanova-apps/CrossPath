import Foundation

@MainActor enum SecureBluetoothPeerBinding {
    static func makeLink(local: UUID, peer: UUID, transportID: UUID, initiator: Bool,
                         directory: URL? = nil, isBlocked: @escaping (UUID) -> Bool) -> SecureBluetoothLink? {
        guard local != peer, !isBlocked(peer),
              let store = try? TrustedPeerStore(localProfileID: local, directory: directory),
              let key = store.independentlyVerifiedKey(for: peer) else { return nil }
        // A dedicated coordinator isolates simultaneous physical links. The signed
        // handshake proves possession of the independently confirmed key.
        let coordinator = SecureSessionCoordinator(local: local, identity: DeviceIdentityService(),
            verifiedKey: { id in id == peer ? key : nil }, isBlocked: isBlocked)
        return SecureBluetoothLink(peer: peer, transportID: transportID, coordinator: coordinator,
                                   maximumFrameSize: 20, initiator: initiator)
    }
    static func permitsBootstrap(_ bootstrap: PublicIdentityBootstrap, store: TrustedPeerStore,
                                 verifiedOnly: Bool) -> Bool {
        if let pinned = store.identity(for: bootstrap.profileID), pinned.publicKey != bootstrap.publicKey { return false }
        return !verifiedOnly || store.independentlyVerifiedKey(for: bootstrap.profileID) == bootstrap.publicKey
    }
    // First contact proves possession, not the person's identity. Persist only after confirmation.
    static func makeBootstrapLink(local: UUID, bootstrap: PublicIdentityBootstrap, transportID: UUID,
                                  initiator: Bool, isBlocked: @escaping (UUID) -> Bool) throws -> SecureBluetoothLink {
        let peer = bootstrap.profileID
        let store = try TrustedPeerStore(localProfileID: local)
        try bootstrap.validate(localID: local, blocked: isBlocked(peer), pinnedKey: store.identity(for: peer)?.publicKey)
        guard permitsBootstrap(bootstrap, store: store,
            verifiedOnly: UserDefaults.standard.bool(forKey: "crosspath.privacy.verifiedOnly")) else {
            throw PublicIdentityBootstrap.Failure.blocked
        }
        let coordinator = SecureSessionCoordinator(local: local, identity: DeviceIdentityService(),
            verifiedKey: { $0 == peer ? bootstrap.publicKey : nil }, isBlocked: isBlocked)
        return SecureBluetoothLink(peer: peer, transportID: transportID, coordinator: coordinator,
            maximumFrameSize: 20, initiator: initiator, onAuthenticated: {
                guard !isBlocked(peer) else { throw PublicIdentityBootstrap.Failure.blocked }
                let fresh = try TrustedPeerStore(localProfileID: local)
                try fresh.pinVerifiedKey(bootstrap.publicKey, for: peer)
            })
    }
}
