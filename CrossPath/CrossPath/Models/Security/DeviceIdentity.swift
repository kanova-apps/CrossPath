import Foundation
import CryptoKit
import Security

nonisolated struct DeviceIdentity: Equatable, Sendable {
    let profileID: UUID
    let publicKey: Data

    var fingerprint: String {
        SHA256.hash(data: publicKey).map { String(format: "%02x", $0) }.joined()
    }
}

nonisolated enum DeviceIdentityError: Error, Equatable, Sendable {
    case keychain(OSStatus)
    case invalidKeyData
}
