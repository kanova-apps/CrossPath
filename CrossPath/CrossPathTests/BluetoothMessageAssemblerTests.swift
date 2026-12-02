import Foundation
import XCTest
@testable import CrossPath

nonisolated final class BluetoothMessageAssemblerTests: XCTestCase {
    @MainActor func testReversedFramesAndDuplicate() throws {
        let payload = Data((0..<512).map { UInt8($0 % 256) })
        let frames = try BluetoothMessageFramer().frames(for: payload, transferID: 1, maximumFrameSize: 20)
        let assembler = BluetoothMessageAssembler()
        let peer = UUID()
        XCTAssertNil(try assembler.receive(frames.last!, from: peer))
        XCTAssertNil(try assembler.receive(frames.last!, from: peer))
        var result: Data?
        for frame in frames.dropLast().reversed() { result = try assembler.receive(frame, from: peer) }
        XCTAssertEqual(result, payload)
        XCTAssertEqual(assembler.pendingCount, 0)
    }
    @MainActor func testPeerIsolationAndCleanup() throws {
        let frames = try BluetoothMessageFramer().frames(for: Data(repeating: 1, count: 30), transferID: 1, maximumFrameSize: 20)
        let assembler = BluetoothMessageAssembler()
        let a = UUID(), b = UUID()
        XCTAssertNil(try assembler.receive(frames[0], from: a))
        XCTAssertNil(try assembler.receive(frames[0], from: b))
        XCTAssertEqual(assembler.pendingCount, 2)
        assembler.removePeer(a)
        XCTAssertEqual(assembler.pendingCount, 1)
        assembler.reset()
        XCTAssertEqual(assembler.pendingCount, 0)
    }
    @MainActor func testConflictingDuplicate() throws {
        let assembler = BluetoothMessageAssembler(), peer = UUID()
        let first = BluetoothMessageFrame(transferID: 1, index: 0, count: 2, payload: Data([1]))
        let conflict = BluetoothMessageFrame(transferID: 1, index: 0, count: 2, payload: Data([2]))
        XCTAssertNil(try assembler.receive(first.encode(), from: peer))
        XCTAssertThrowsError(try assembler.receive(conflict.encode(), from: peer))
        XCTAssertEqual(assembler.pendingCount, 0)
    }
}
