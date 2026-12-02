import Foundation
import CryptoKit

/// Public discovery metadata only. This is NOT proof of key possession.
nonisolated struct PublicIdentityBootstrap: Equatable, Sendable {
    static let version: UInt8 = 1
    static let encodedSize = 49
    let profileID: UUID
    let publicKey: Data

    enum Failure: Error { case malformed, selfIdentity, blocked, keyChanged }

    func encode() throws -> Data {
        guard publicKey.count == 32,
              (try? Curve25519.Signing.PublicKey(rawRepresentation: publicKey)) != nil else { throw Failure.malformed }
        var bytes = profileID.uuid
        var result = Data([Self.version])
        withUnsafeBytes(of: &bytes) { result.append(contentsOf: $0) }
        result.append(publicKey)
        return result
    }

    static func decode(_ data: Data) throws -> Self {
        guard data.count == encodedSize, data.first == version else { throw Failure.malformed }
        let b = Array(data)
        let id = UUID(uuid: (b[1],b[2],b[3],b[4],b[5],b[6],b[7],b[8],b[9],b[10],b[11],b[12],b[13],b[14],b[15],b[16]))
        let value = Self(profileID: id, publicKey: Data(b[17..<49]))
        _ = try value.encode()
        return value
    }

    /// Checks policy without persisting or upgrading trust. The handshake must
    /// prove possession of this exact key before any profile is disclosed.
    func validate(localID: UUID, blocked: Bool, pinnedKey: Data?) throws {
        _ = try encode()
        guard profileID != localID else { throw Failure.selfIdentity }
        guard !blocked else { throw Failure.blocked }
        if let pinnedKey, pinnedKey != publicKey { throw Failure.keyChanged }
    }
}

@MainActor extension DeviceIdentityService {
    func publicBootstrap(for profileID: UUID) throws -> Data {
        let identity = try identity(for: profileID)
        return try PublicIdentityBootstrap(profileID: identity.profileID, publicKey: identity.publicKey).encode()
    }
}
