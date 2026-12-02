import Foundation
import XCTest
@testable import CrossPath

nonisolated final class NetworkingCardCodecTests: XCTestCase {
    @MainActor func testRoundTripAndTampering() throws {
        let codec = NetworkingCardCodec()
        let profile = UserProfile(name: "Test User", profession: "Engineer")
        let text = try codec.encode(profile)
        let card = try codec.decode(text)
        XCTAssertEqual(card.profile.id, profile.id)
        XCTAssertEqual(card.profile.name, profile.name)
        XCTAssertEqual(card.publicKey.count, 32)
        XCTAssertNil(card.profile.availability)
        let prefix = "crosspath:card:1:"
        var bytes = try XCTUnwrap(Data(base64Encoded: String(text.dropFirst(prefix.count))))
        bytes[bytes.count - 1] ^= 1
        XCTAssertThrowsError(try codec.decode(prefix + bytes.base64EncodedString()))
    }
    @MainActor func testMalformedInput() {
        let codec = NetworkingCardCodec()
        XCTAssertThrowsError(try codec.decode("https://example.com"))
        XCTAssertThrowsError(try codec.decode("crosspath:card:1:AAAA"))
        XCTAssertThrowsError(try codec.decode(String(repeating: "a", count: 1025)))
    }
}
