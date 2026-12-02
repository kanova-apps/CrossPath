import XCTest
@testable import CrossPath

final class EventInvitationTests: XCTestCase {
    func testInvitationRoundTripAndExpiry() throws {
        let now = Date.now
        let event = NetworkingEvent(id: UUID(), name: "Tech Meetup", category: .technology, startsAt: now, endsAt: now.addingTimeInterval(3600))
        let text = try EventInvitationCodec.encode(event, at: now)
        XCTAssertEqual(try EventInvitationCodec.decode(text, at: now), event)
        XCTAssertThrowsError(try EventInvitationCodec.decode(text, at: event.endsAt))
        XCTAssertThrowsError(try EventInvitationCodec.decode("invalid", at: now))
    }
    func testPresenceAndProfileCodec() throws {
        let now = Date.now
        let event = NetworkingEvent(id: UUID(), name: "Meetup", category: .business, startsAt: now, endsAt: now.addingTimeInterval(3600))
        var profile = UserProfile(name: "Test")
        profile.eventPresence = event.presence
        let codec = BluetoothProfileCodec()
        let data = try codec.encode(profile)
        XCTAssertLessThanOrEqual(data.count, 512)
        XCTAssertEqual(try codec.decode(data).eventPresence, event.presence)
        XCTAssertTrue(event.presence.matches(event, at: now))
        XCTAssertFalse(event.presence.matches(event, at: event.endsAt))
        XCTAssertNil(try JSONDecoder().decode(UserProfile.self, from: JSONEncoder().encode(profile)).eventPresence)
    }
}
