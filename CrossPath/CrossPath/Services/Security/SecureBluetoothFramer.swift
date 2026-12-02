import Foundation

nonisolated struct SecureBluetoothFramer: Sendable {
    func frames(for payload: Data, transferID: UInt16,
                maximumFrameSize: Int) throws -> [Data] {
        let maximum = SecureBluetoothFrame.maximumPayloadSize
        guard !payload.isEmpty else { throw ConnectionTransportError.invalidMessage }
        guard payload.count <= maximum else {
            throw ConnectionTransportError.payloadTooLarge(actual: payload.count, maximum: maximum)
        }
        guard maximumFrameSize > SecureBluetoothFrame.headerSize else {
            throw ConnectionTransportError.invalidFrame
        }
        let capacity = min(maximum, maximumFrameSize - SecureBluetoothFrame.headerSize)
        let bytes = Array(payload)
        let count = (bytes.count + capacity - 1) / capacity
        return try (0..<count).map { index in
            let start = index * capacity
            let end = min(start + capacity, bytes.count)
            return try SecureBluetoothFrame(transferID: transferID, index: index,
                count: count, payload: Data(bytes[start..<end])).encode()
        }
    }
}
