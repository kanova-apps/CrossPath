import Foundation

nonisolated struct BluetoothPeerHandshake: Codable, Equatable, Sendable {
    static let currentVersion = 1
    let version: Int
    let profileID: UUID
    let recipientID: UUID
    let nonce: UUID
    enum CodingKeys: String, CodingKey { case version = "v", profileID = "p", recipientID = "r", nonce = "n" }
    init(profileID: UUID, recipientID: UUID, nonce: UUID = UUID()) {
        version = Self.currentVersion
        self.profileID = profileID
        self.recipientID = recipientID
        self.nonce = nonce
    }
    var isValid: Bool { version == Self.currentVersion && profileID != recipientID }
    func isAddressed(to profileID: UUID) -> Bool { recipientID == profileID }
}
