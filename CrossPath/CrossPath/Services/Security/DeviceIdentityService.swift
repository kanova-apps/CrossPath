import Foundation
import CryptoKit
import Security

@MainActor final class DeviceIdentityService {
    private let service: String

    init(service: String = "ca.kanova.CrossPath.device-signing.v1") {
        self.service = service
    }

    func identity(for profileID: UUID) throws -> DeviceIdentity {
        let key = try loadOrCreate(for: profileID)
        return DeviceIdentity(profileID: profileID, publicKey: key.publicKey.rawRepresentation)
    }

    func sign(_ data: Data, for profileID: UUID) throws -> Data {
        try loadOrCreate(for: profileID).signature(for: data)
    }

    // Deletes only this app's signing-key service, including previous profile IDs.
    func deleteAllIdentities() throws {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service, kSecAttrSynchronizable as String: false]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw DeviceIdentityError.keychain(status)
        }
    }

    private func query(for profileID: UUID) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: profileID.uuidString,
         kSecAttrSynchronizable as String: false]
    }

    private func load(for profileID: UUID) throws -> Curve25519.Signing.PrivateKey? {
        var attributes = query(for: profileID)
        attributes[kSecReturnData as String] = true
        attributes[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(attributes as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw DeviceIdentityError.keychain(status) }
        guard let data = result as? Data, data.count == 32,
              let key = try? Curve25519.Signing.PrivateKey(rawRepresentation: data) else {
            throw DeviceIdentityError.invalidKeyData
        }
        return key
    }

    private func loadOrCreate(for profileID: UUID) throws -> Curve25519.Signing.PrivateKey {
        if let key = try load(for: profileID) { return key }
        let key = Curve25519.Signing.PrivateKey()
        var attributes = query(for: profileID)
        attributes[kSecValueData as String] = key.rawRepresentation
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let status = SecItemAdd(attributes as CFDictionary, nil)
        if status == errSecDuplicateItem {
            guard let existing = try load(for: profileID) else {
                throw DeviceIdentityError.keychain(status)
            }
            return existing
        }
        guard status == errSecSuccess else { throw DeviceIdentityError.keychain(status) }
        return key
    }
}
