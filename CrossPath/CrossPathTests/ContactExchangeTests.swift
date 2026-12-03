import XCTest
@testable import CrossPath

final class ContactExchangeTests: XCTestCase {
    func testRoundTrip() throws {
        let value = ContactExchange(requestID: UUID(), card: ContactCard(email: "alex@example.com", phone: "+14165550123", linkedIn: "alex-example", whatsApp: "+14165550123"))
        XCTAssertEqual(try ContactExchange.decode(value.encode()), value)
    }
    func testInvalidCards() throws {
        XCTAssertThrowsError(try ContactExchange(requestID: UUID(), card: ContactCard()).encode())
        XCTAssertFalse(ContactCard(email: "a@example.com?subject=x").isValid)
        XCTAssertFalse(ContactCard(phone: "+123;456789").isValid)
        XCTAssertFalse(ContactCard(linkedIn: "https://evil.example").isValid)
        XCTAssertThrowsError(try ContactExchange.decode(Data(repeating: 0, count: 512)))
    }
    func testSafeDestinations() {
        let card = ContactCard(email: "a@example.com", phone: "+14165550123", linkedIn: "alex", whatsApp: "+14165550123")
        XCTAssertEqual(card.emailURL?.scheme, "mailto")
        XCTAssertEqual(card.phoneURL?.scheme, "tel")
        XCTAssertEqual(card.linkedInURL?.host, "www.linkedin.com")
        XCTAssertEqual(card.whatsAppURL?.host, "wa.me")
    }
    func testPacketKind() throws {
        let packet = try SecureBluetoothPacket(kind: .contact, payload: Data(repeating: 0, count: 37))
        XCTAssertEqual(try SecureBluetoothPacket(data: packet.encode()), packet)
        XCTAssertThrowsError(try SecureBluetoothPacket(kind: .contact, payload: Data(repeating: 0, count: 549)))
    }
}
