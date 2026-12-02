import Foundation
import CryptoKit

nonisolated struct TrustedPeerIdentity: Codable, Equatable, Sendable {
    let profileID: UUID
    let publicKey: Data
    let firstSeenAt: Date
    var independentlyVerifiedAt: Date? = nil

    var fingerprint: String {
        SHA256.hash(data: publicKey).map { String(format: "%02x", $0) }.joined()
    }
}

nonisolated enum TrustedPeerError: Error, Equatable, Sendable {
    case selfIdentity, invalidKey, keyChanged, capacityReached, invalidStore, fingerprintMismatch, unknownPeer
}
