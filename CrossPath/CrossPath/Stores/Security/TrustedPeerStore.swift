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

    private static func validKey(_ data: Data) -> Bool {
        data.count == 32 && (try? Curve25519.Signing.PublicKey(rawRepresentation: data)) != nil
    }
}
