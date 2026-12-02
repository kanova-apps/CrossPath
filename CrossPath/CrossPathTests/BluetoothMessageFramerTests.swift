import Foundation
import XCTest
@testable import CrossPath

nonisolated final class BluetoothMessageFramerTests: XCTestCase {
    func testMaximumPayloadAtTwentyBytes() throws {
        let frames = try BluetoothMessageFramer().frames(for: Data(repeating: 42, count: 512), transferID: 1, maximumFrameSize: 20)
        XCTAssertEqual(frames.count, 40)
        XCTAssertTrue(frames.allSatisfy { $0.count <= 20 })
        XCTAssertEqual(try BluetoothMessageFrame(data: frames[0]).count, 40)
    }
    func testInvalidSizes() {
        let framer = BluetoothMessageFramer()
        XCTAssertThrowsError(try framer.frames(for: Data(), transferID: 1, maximumFrameSize: 20))
        XCTAssertThrowsError(try framer.frames(for: Data(repeating: 0, count: 513), transferID: 1, maximumFrameSize: 20))
        XCTAssertThrowsError(try framer.frames(for: Data([1]), transferID: 1, maximumFrameSize: 7))
    }
    func testFrameRoundTrip() throws {
        let frame = BluetoothMessageFrame(transferID: 65535, index: 1, count: 2, payload: Data([1, 2]))
        XCTAssertEqual(try BluetoothMessageFrame(data: frame.encode()), frame)
        XCTAssertThrowsError(try BluetoothMessageFrame(data: Data([1, 2])))
    }
}
