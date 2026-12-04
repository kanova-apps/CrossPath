import Foundation
import XCTest
@testable import CrossPath

final class ContentModerationServiceTests: XCTestCase {
    @MainActor func testNormalizationAndBoundaries() {
        XCTAssertFalse(ContentModerationService.allows("KILL YOURSELF"))
        XCTAssertFalse(ContentModerationService.allows("kill---yourself"))
        XCTAssertFalse(ContentModerationService.allows("k\u{200B}ill yourself"))
        XCTAssertTrue(ContentModerationService.allows("Skill yourself in Swift"))
        XCTAssertTrue(ContentModerationService.allows("Software engineer"))
    }
    @MainActor func testExpandedRulesAndHistoricalDisplay() {
        XCTAssertFalse(ContentModerationService.allows("I WILL HURT YOU"))
        XCTAssertFalse(ContentModerationService.allows("send me your verification code"))
        XCTAssertFalse(ContentModerationService.allows("send---nude---photos"))
        XCTAssertTrue(ContentModerationService.allows("Please never share passwords"))
        XCTAssertEqual(ContentModerationService.displayText("i will hurt you"), "Message hidden by safety filter.")
        XCTAssertEqual(ContentModerationService.displayText("Hello"), "Hello")
    }
    @MainActor func testCommonObfuscationAndBenignText() {
        XCTAssertFalse(ContentModerationService.allows("k1ll y0urself"))
        XCTAssertFalse(ContentModerationService.allows("send me your OTP"))
        XCTAssertFalse(ContentModerationService.allows("I will stalk you"))
        XCTAssertTrue(ContentModerationService.allows("iOS 17 and Swift 5"))
        XCTAssertTrue(ContentModerationService.allows("Never share your OTP"))
    }
    @MainActor func testProfileCodecRejectsContent() throws {
        var profile = UserProfile()
        profile.name = "Alex"
        profile.bio = "kill yourself"
        XCTAssertThrowsError(try BluetoothProfileCodec().encode(profile))
        let legacy = try JSONEncoder().encode(profile)
        XCTAssertThrowsError(try BluetoothProfileCodec().decode(legacy))
    }
    @MainActor func testChatWireRejectsContent() throws {
        let message = BluetoothChatMessage(requestID: UUID(), senderID: UUID(), recipientID: UUID(), text: "kill yourself")
        XCTAssertThrowsError(try message.encode())
        XCTAssertThrowsError(try BluetoothChatMessage.decode(JSONEncoder().encode(message)))
    }
    @MainActor func testEventRejectsContent() {
        let now = Date()
        let event = NetworkingEvent(id: UUID(), name: "kill yourself", category: .custom, startsAt: now, endsAt: now.addingTimeInterval(3600))
        XCTAssertFalse(event.isValid(at: now))
    }
}
