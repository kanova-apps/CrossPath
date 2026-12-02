import Foundation
import XCTest
@testable import CrossPath

nonisolated final class BluetoothConnectionWireCodecTests: XCTestCase {
    func testHandshakeRoundTrip() throws {
        let value = BluetoothPeerHandshake(profileID: UUID(), recipientID: UUID())
        let codec = BluetoothConnectionWireCodec()
        let data = try codec.encode(.handshake(value))
        XCTAssertEqual(data.first, 1)
        guard case .handshake(let decoded) = try codec.decode(data) else { return XCTFail("Wrong packet type") }
        XCTAssertEqual(decoded, value)
    }
    func testMessageRoundTrip() throws {
        let value = ConnectionMessage(requestID: UUID(), type: .cancel, senderID: UUID(), recipientID: UUID())
        let codec = BluetoothConnectionWireCodec()
        let data = try codec.encode(.message(value))
        XCTAssertEqual(data.first, 2)
        guard case .message(let decoded) = try codec.decode(data) else { return XCTFail("Wrong packet type") }
        XCTAssertEqual(decoded, value)
    }
    func testInvalidWirePackets() {
        let codec = BluetoothConnectionWireCodec()
        for data in [Data(), Data([1]), Data([99, 0]), Data([1, 255]), Data([2, 255]), Data(repeating: 1, count: 513)] {
            XCTAssertThrowsError(try codec.decode(data))
        }
    }
    func testSelfHandshakeRejected() {
        let id = UUID()
        XCTAssertThrowsError(try BluetoothConnectionWireCodec().encode(.handshake(.init(profileID: id, recipientID: id))))
    }
    @MainActor func testFullWireFramingRoundTrip() throws {
        let message = ConnectionMessage(requestID: UUID(), type: .accept, senderID: UUID(), recipientID: UUID())
        let codec = BluetoothConnectionWireCodec()
        let data = try codec.encode(.message(message))
        let frames = try BluetoothMessageFramer().frames(for: data, transferID: 42, maximumFrameSize: 20)
        let assembler = BluetoothMessageAssembler()
        let peer = UUID()
        var completed: Data?
        for frame in frames { completed = try assembler.receive(frame, from: peer) }
        guard case .message(let decoded) = try codec.decode(XCTUnwrap(completed)) else { return XCTFail("Wrong packet type") }
        XCTAssertEqual(decoded, message)
    }
}
