import Foundation
import CryptoKit

@MainActor final class TrustedPeerStore {
    private struct State: Codable {
        let version: Int
        let localProfileID: UUID
        var peers: [TrustedPeerIdentity]
    }
    private let fileURL: URL
    private var state: State
    private static let capacity = 5000

    init(localProfileID: UUID, directory: URL? = nil) throws {
        let root = try directory ?? FileManager.default.url(for: .applicationSupportDirectory,
            in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("CrossPath/TrustedPeers", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        fileURL = root.appendingPathComponent(localProfileID.uuidString + ".json")
        do {
            let loaded = try JSONDecoder().decode(State.self, from: Data(contentsOf: fileURL))
            guard loaded.version == 1, loaded.localProfileID == localProfileID,
                  loaded.peers.count <= Self.capacity,
                  Set(loaded.peers.map(\.profileID)).count == loaded.peers.count,
                  loaded.peers.allSatisfy({ $0.profileID != localProfileID && Self.validKey($0.publicKey) }) else {
                throw TrustedPeerError.invalidStore
            }
            state = loaded
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            state = State(version: 1, localProfileID: localProfileID, peers: [])
        }
    }

    func identity(for profileID: UUID) -> TrustedPeerIdentity? {
        state.peers.first { $0.profileID == profileID }
    }

    // Call ONLY after verifying a signature and sender/recipient binding.
    // First use pins a key; it does not verify a person's identity.
    @discardableResult
    func pinVerifiedKey(_ publicKey: Data, for profileID: UUID) throws -> TrustedPeerIdentity {
        guard profileID != state.localProfileID else { throw TrustedPeerError.selfIdentity }
        guard Self.validKey(publicKey) else { throw TrustedPeerError.invalidKey }
        if let existing = identity(for: profileID) {
            guard existing.publicKey == publicKey else { throw TrustedPeerError.keyChanged }
            return existing
        }
        guard state.peers.count < Self.capacity else { throw TrustedPeerError.capacityReached }
        let peer = TrustedPeerIdentity(profileID: profileID, publicKey: publicKey, firstSeenAt: .now)
        var next = state
        next.peers.append(peer)
        try JSONEncoder().encode(next).write(to: fileURL, options: [.atomic, .completeFileProtection])
        state = next
        return peer
    }

    // The caller must obtain this fingerprint independently, not from the same BLE packet.
    func confirmFingerprint(_ fingerprint: String, for profileID: UUID) throws {
        guard let index = state.peers.firstIndex(where: { $0.profileID == profileID }) else {
            throw TrustedPeerError.unknownPeer
        }
        guard state.peers[index].fingerprint == fingerprint.lowercased() else {
            throw TrustedPeerError.fingerprintMismatch
        }
        var next = state
        next.peers[index].independentlyVerifiedAt = .now
        try JSONEncoder().encode(next).write(to: fileURL, options: [.atomic, .completeFileProtection])
        state = next
    }

    func independentlyVerifiedKey(for profileID: UUID) -> Data? {
        guard let peer = identity(for: profileID), peer.independentlyVerifiedAt != nil else { return nil }
        return peer.publicKey
    }

    var identities: [TrustedPeerIdentity] {
        state.peers.sorted { $0.firstSeenAt > $1.firstSeenAt }
    }

    // Remove independent verification but retain the pinned key to prevent key substitution.
    func revokeVerification(for profileID: UUID) throws {
        guard let index = state.peers.firstIndex(where: { $0.profileID == profileID }) else {
            throw TrustedPeerError.unknownPeer
        }
        var next = state
        next.peers[index].independentlyVerifiedAt = nil
        try JSONEncoder().encode(next).write(to: fileURL, options: [.atomic, .completeFileProtection])
        state = next
    }

    private static func validKey(_ data: Data) -> Bool {
        data.count == 32 && (try? Curve25519.Signing.PublicKey(rawRepresentation: data)) != nil
    }
}
