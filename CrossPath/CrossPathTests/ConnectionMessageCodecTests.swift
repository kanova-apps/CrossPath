import Foundation
import XCTest
@testable import CrossPath

nonisolated final class ConnectionMessageCodecTests: XCTestCase {
    private func message(_ type: ConnectionMessageType = .request) -> ConnectionMessage {
        ConnectionMessage(requestID: UUID(), type: type, senderID: UUID(), recipientID: UUID(),
            createdAt: Date(timeIntervalSinceReferenceDate: 100),
            expiresAt: type == .request ? Date(timeIntervalSinceReferenceDate: 200) : nil,
            acknowledgedMessageID: type == .acknowledgment ? UUID() : nil)
    }
    func testAllMessageTypesRoundTrip() throws {
        for type in ConnectionMessageType.allCases {
            let value = message(type)
            let codec = ConnectionMessageCodec()
            XCTAssertEqual(try codec.decode(codec.encode(value)), value)
        }
    }
    func testUnsupportedVersion() throws {
        let codec = ConnectionMessageCodec()
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: codec.encode(message())) as? [String: Any])
        json["v"] = 99
        XCTAssertThrowsError(try codec.decode(JSONSerialization.data(withJSONObject: json))) {
            XCTAssertEqual($0 as? ConnectionTransportError, .unsupportedVersion(99))
        }
    }
    func testMalformedAndOversizedData() {
        let codec = ConnectionMessageCodec()
        for data in [Data(), Data([255]), Data(repeating: 0, count: 513)] {
            XCTAssertThrowsError(try codec.decode(data))
        }
    }
    func testInvalidRequestAndAck() {
        let codec = ConnectionMessageCodec()
        for type in [ConnectionMessageType.request, .acknowledgment] {
            let value = ConnectionMessage(requestID: UUID(), type: type, senderID: UUID(), recipientID: UUID())
            XCTAssertThrowsError(try codec.encode(value))
        }
    }
    func testAcknowledgmentCorrelation() throws {
        let request = message()
        let ack = try XCTUnwrap(ConnectionMessage.acknowledgment(for: request))
        XCTAssertEqual(ack.acknowledgedMessageID, request.id)
        XCTAssertEqual(ack.requestID, request.requestID)
        XCTAssertEqual(ack.senderID, request.recipientID)
        XCTAssertEqual(ack.recipientID, request.senderID)
        XCTAssertNil(ConnectionMessage.acknowledgment(for: ack))
    }
}
