import Foundation

nonisolated struct BluetoothMessageFrame: Equatable, Sendable {
    static let version: UInt8 = 1
    static let headerSize = 7
    static let maximumPayloadSize = ConnectionPolicy.maximumMessageSize

    let transferID: UInt16
    let index: Int
    let count: Int
    let payload: Data

    var isValid: Bool {
        count > 0 && count <= Self.maximumPayloadSize &&
        index >= 0 && index < count && !payload.isEmpty &&
        payload.count <= Self.maximumPayloadSize
    }

    func encode() throws -> Data {
        guard isValid else { throw ConnectionTransportError.invalidFrame }
        let fields = [transferID, UInt16(index), UInt16(count)]
        var data = Data([Self.version])
        for field in fields {
            data.append(UInt8(field >> 8))
            data.append(UInt8(field & 0xff))
        }
        data.append(payload)
        return data
    }

    init(transferID: UInt16, index: Int, count: Int, payload: Data) {
        self.transferID = transferID
        self.index = index
        self.count = count
        self.payload = payload
    }

    init(data: Data) throws {
        guard data.count > Self.headerSize,
              data.count <= Self.headerSize + Self.maximumPayloadSize else {
            throw ConnectionTransportError.invalidFrame
        }
        let bytes = Array(data)
        guard bytes[0] == Self.version else {
            throw ConnectionTransportError.unsupportedVersion(Int(bytes[0]))
        }
        func field(_ offset: Int) -> UInt16 {
            UInt16(bytes[offset]) << 8 | UInt16(bytes[offset + 1])
        }
        self.init(transferID: field(1), index: Int(field(3)),
                  count: Int(field(5)), payload: Data(bytes.dropFirst(Self.headerSize)))
        guard isValid else { throw ConnectionTransportError.invalidFrame }
    }
}
