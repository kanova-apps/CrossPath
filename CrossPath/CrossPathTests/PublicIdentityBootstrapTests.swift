import XCTest
import Foundation
import CryptoKit
@testable import CrossPath

final class PublicIdentityBootstrapTests: XCTestCase {
    func testRoundTripAndLength() throws {
        let value = PublicIdentityBootstrap(profileID: UUID(), publicKey: Curve25519.Signing.PrivateKey().publicKey.rawRepresentation)
        let bytes = try value.encode()
        XCTAssertEqual(bytes.count, 49)
        XCTAssertEqual(try PublicIdentityBootstrap.decode(bytes), value)
        XCTAssertThrowsError(try PublicIdentityBootstrap.decode(Data(bytes.dropLast())))
        XCTAssertThrowsError(try PublicIdentityBootstrap.decode(Data([2]) + Data(bytes.dropFirst())))
    }
    func testPolicy() throws {
        let value = PublicIdentityBootstrap(profileID: UUID(), publicKey: Curve25519.Signing.PrivateKey().publicKey.rawRepresentation)
        XCTAssertNoThrow(try value.validate(localID: UUID(), blocked: false, pinnedKey: nil))
        XCTAssertThrowsError(try value.validate(localID: value.profileID, blocked: false, pinnedKey: nil))
        XCTAssertThrowsError(try value.validate(localID: UUID(), blocked: true, pinnedKey: nil))
        XCTAssertThrowsError(try value.validate(localID: UUID(), blocked: false, pinnedKey: Curve25519.Signing.PrivateKey().publicKey.rawRepresentation))
    }
}
