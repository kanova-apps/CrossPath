import Foundation

@MainActor final class BluetoothConnectionSecurity {
    private let identityService = DeviceIdentityService()
    private let signatures = ConnectionSignatureService()
    private let directory: URL?

    init(directory: URL? = nil) { self.directory = directory }

    private func trustedStore(for id: UUID) throws -> TrustedPeerStore {
        try TrustedPeerStore(localProfileID: id, directory: directory)
    }

    func encode(_ message: ConnectionMessage, localProfileID: UUID) throws -> Data {
        try signatures.encode(signatures.sign(message, localProfileID: localProfileID, identityService: identityService))
    }

    func verify(_ data: Data, expectedSender: UUID, localProfileID: UUID, now: Date = .now) throws -> ConnectionMessage {
        let envelope = try signatures.decode(data)
        let trusted = try trustedStore(for: localProfileID).identity(for: expectedSender)
        let message = try signatures.verify(envelope, expectedSender: expectedSender,
            localProfileID: localProfileID, trustedPublicKey: trusted?.publicKey ?? envelope.publicKey)
        // Bound freshness without breaking the existing 24-hour retry window.
        let age = now.timeIntervalSince(message.createdAt)
        guard age >= -120, age <= ConnectionPolicy.requestExpiration,
              !message.isExpired(at: now) else { throw ConnectionTransportError.invalidMessage }
        return message
    }

    // Only invoked synchronously after verify and session validation succeed.
    func pinVerifiedKey(from data: Data, sender: UUID, localProfileID: UUID) throws {
        let envelope = try signatures.decode(data)
        _ = try trustedStore(for: localProfileID).pinVerifiedKey(envelope.publicKey, for: sender)
    }
}
