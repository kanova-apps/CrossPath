import Foundation
import CryptoKit

nonisolated struct ScannedNetworkingCard: Equatable, Sendable {
    let profile: UserProfile
    let publicKey: Data
    var fingerprint: String {
        DeviceIdentity(profileID: profile.id, publicKey: publicKey).fingerprint
    }
}

nonisolated enum NetworkingCardError: LocalizedError {
    case invalidCard, invalidSignature, blockedOrSelf, keyChanged
    var errorDescription: String? {
        switch self {
        case .invalidCard: "Invalid or unsupported CrossPath card."
        case .invalidSignature: "Card signature is invalid."
        case .blockedOrSelf: "You cannot save your own card or a blocked profile."
        case .keyChanged: "This profile has a different trusted key."
        }
    }
}

@MainActor struct NetworkingCardCodec {
    private static let prefix = "crosspath:card:1:"
    private static let domain = Data("CrossPath.NetworkingCard.v1\u{0}".utf8)
    private let codec = BluetoothProfileCodec()

    func encode(_ profile: UserProfile, identityService: DeviceIdentityService? = nil) throws -> String {

        let identityService = identityService ?? DeviceIdentityService()

        var shared = profile
        shared.availability = nil
        shared.eventPresence = nil

        let payload = try codec.encode(shared)

        let identity = try identityService.identity(for: profile.id)

        let signature = try identityService.sign(
            Self.domain + identity.publicKey + payload,
            for: profile.id
        )

        return Self.prefix + (
            identity.publicKey + signature + payload
        ).base64EncodedString()
    }

    func decode(_ text: String) throws -> ScannedNetworkingCard {
        guard text.utf8.count <= 1024, text.hasPrefix(Self.prefix),
              let data = Data(base64Encoded: String(text.dropFirst(Self.prefix.count))),
              data.count > 96, data.count <= 608 else { throw NetworkingCardError.invalidCard }
        let key = Data(data.prefix(32))
        let signature = Data(data.dropFirst(32).prefix(64))
        let payload = Data(data.dropFirst(96))
        guard let publicKey = try? Curve25519.Signing.PublicKey(rawRepresentation: key),
              publicKey.isValidSignature(signature, for: Self.domain + key + payload) else {
            throw NetworkingCardError.invalidSignature
        }
        var profile = try codec.decode(payload)
        profile.availability = nil
        profile.eventPresence = nil
        return ScannedNetworkingCard(profile: profile, publicKey: key)
    }
}
