import Foundation
import XCTest
@testable import CrossPath

final class SecureProfileExchangeTests: XCTestCase {
    @MainActor func testProfileIdentityValidation() throws {
        let profile = UserProfile(name: "Test")
        let data = try BluetoothProfileCodec().encode(profile)
        XCTAssertEqual(try SecureBluetoothLink.validateProfileData(data, expectedID: profile.id).id, profile.id)
        XCTAssertThrowsError(try SecureBluetoothLink.validateProfileData(data, expectedID: UUID()))
        XCTAssertThrowsError(try SecureBluetoothLink.validateProfileData(Data(), expectedID: profile.id))
    }
}
