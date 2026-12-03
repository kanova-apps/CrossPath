import Foundation

/// Dedicated secure characteristic wire format; never decode as legacy traffic.
nonisolated struct SecureBluetoothPacket: Equatable, Sendable {
    enum Kind: UInt8, Sendable { case hello = 1, response, finished, confirmation, profile, connection, contact, chat }
    enum Failure: Error { case invalidPacket }
    static let maximumSize = 550
    let kind: Kind
    let payload: Data

    init(kind: Kind, payload: Data) throws {
        switch kind {
        case .hello, .response: guard payload.count == 96 else { throw Failure.invalidPacket }
        case .finished, .confirmation: guard (36...548).contains(payload.count) else { throw Failure.invalidPacket }
        case .profile, .connection, .contact, .chat: guard (37...548).contains(payload.count) else { throw Failure.invalidPacket }
        }
        self.kind = kind; self.payload = payload
    }
    func encode() -> Data { Data([1, kind.rawValue]) + payload }
    init(data: Data) throws {
        guard (3...Self.maximumSize).contains(data.count) else { throw Failure.invalidPacket }
        let bytes = Array(data.prefix(2))
        guard bytes[0] == 1, let kind = Kind(rawValue: bytes[1]) else { throw Failure.invalidPacket }
        try self.init(kind: kind, payload: Data(data.dropFirst(2)))
    }
}
