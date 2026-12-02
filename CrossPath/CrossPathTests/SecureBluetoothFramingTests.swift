import Foundation
import XCTest
@testable import CrossPath

nonisolated final class SecureBluetoothFramingTests: XCTestCase {
    @MainActor func testMaximumPacketRoundTrip() throws {
        let packet = try SecureBluetoothPacket(kind: .profile, payload: Data(repeating: 42, count: 548))
        let frames = try SecureBluetoothFramer().frames(for: packet.encode(), transferID: 1, maximumFrameSize: 20)
        XCTAssertEqual(frames.count, 43)
        let assembler = SecureBluetoothAssembler()
        let peer = UUID()
        var result: Data?
        for frame in frames.reversed() { result = try assembler.receive(frame, from: peer) ?? result }
        XCTAssertEqual(try SecureBluetoothPacket(data: XCTUnwrap(result)), packet)
    }
    func testRejectOversizedAndLegacyFrames() throws {
        XCTAssertThrowsError(try SecureBluetoothFramer().frames(for: Data(repeating: 0, count: 551), transferID: 1, maximumFrameSize: 20))
        let legacy = try BluetoothMessageFrame(transferID: 1, index: 0, count: 1, payload: Data([1])).encode()
        XCTAssertThrowsError(try SecureBluetoothFrame(data: legacy))
        XCTAssertThrowsError(try SecureBluetoothPacket(kind: .hello, payload: Data([1])))
    }
}
