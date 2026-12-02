import Foundation

nonisolated struct BluetoothConnectionWireCodec: Sendable {
    enum Packet: Sendable { case handshake(BluetoothPeerHandshake), message(ConnectionMessage) }
    private let codec = ConnectionMessageCodec()
    func encode(_ packet: Packet) throws -> Data {
        let tag: UInt8
        let payload: Data
        switch packet {
        case .handshake(let value):
            guard value.isValid else { throw ConnectionTransportError.invalidMessage }
            tag = 1; payload = try JSONEncoder().encode(value)
        case .message(let value):
            tag = 2; payload = try codec.encode(value)
        }
        var data = Data([tag]); data.append(payload)
        guard data.count <= ConnectionPolicy.maximumMessageSize else {
            throw ConnectionTransportError.payloadTooLarge(actual: data.count, maximum: ConnectionPolicy.maximumMessageSize)
        }
        return data
    }
    func decode(_ data: Data) throws -> Packet {
        guard data.count > 1, data.count <= ConnectionPolicy.maximumMessageSize, let tag = data.first else {
            throw ConnectionTransportError.invalidMessage
        }
        let payload = Data(data.dropFirst())
        switch tag {
        case 1:
            let value = try JSONDecoder().decode(BluetoothPeerHandshake.self, from: payload)
            guard value.isValid else { throw ConnectionTransportError.invalidMessage }
            return .handshake(value)
        case 2: return .message(try codec.decode(payload))
        default: throw ConnectionTransportError.invalidMessage
        }
    }
}
