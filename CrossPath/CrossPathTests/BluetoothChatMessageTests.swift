import XCTest
@testable import CrossPath

final class BluetoothChatMessageTests: XCTestCase {
    private func message(_ text: String) -> BluetoothChatMessage {
        BluetoothChatMessage(requestID: UUID(), senderID: UUID(), recipientID: UUID(), text: text)
    }
    func testRoundTrip() throws {
        let value = message("Hello! My number is +14165550142")
        XCTAssertEqual(try BluetoothChatMessage.decode(value.encode()), value)
    }
    func testInvalidText() {
        XCTAssertThrowsError(try message("  ").encode())
        XCTAssertThrowsError(try message(String(repeating: "😀", count: 61)).encode())
        XCTAssertThrowsError(try BluetoothChatMessage.decode(Data(repeating: 0, count: 512)))
    }
    func testAcknowledgment() throws {
        let original = message("Hello")
        let ack = try XCTUnwrap(original.acknowledgment())
        XCTAssertTrue(ack.matchesAcknowledgment(original))
        XCTAssertFalse(ack.matchesAcknowledgment(message("Other")))
        XCTAssertNil(ack.acknowledgment())
        XCTAssertEqual(try BluetoothChatMessage.decode(ack.encode()), ack)
    }
    func testEscapedTextWireLimit() {
        XCTAssertThrowsError(try message(String(repeating: "\n", count: 239) + "a").encode())
    }
}
