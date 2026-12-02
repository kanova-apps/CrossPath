//
//  BluetoothProfileCodecTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-02.
//

import XCTest
import Foundation

@testable import CrossPath

final class BluetoothProfileCodecTests: XCTestCase {

    private let codec = BluetoothProfileCodec()

    // MARK: - Round Trip

    func testProfileRoundTrip() throws {

        let profile = UserProfile(
            name: "Alex",
            profession: "Engineer",
            bio: "Building mobile applications.",
            interests: ["Swift", "AI"],
            intents: [.professional, .startup],
            networkingGoals: [.startupOpportunity],
            networkingOfferings: [.technicalCofounding]
        )

        let data = try codec.encode(profile)

        let decoded = try codec.decode(data)

        XCTAssertEqual(profile, decoded)
    }

    // MARK: - Empty Preferences

    func testEmptyPreferencesRoundTrip() throws {

        let profile = UserProfile(
            name: "Alex",
            interests: [],
            intents: [],
            networkingGoals: [],
            networkingOfferings: []
        )

        let data = try codec.encode(profile)

        let decoded = try codec.decode(data)

        XCTAssertEqual(profile, decoded)
    }

    // MARK: - Availability

    func testAvailabilityRoundTrip() throws {

        let profile = UserProfile(
            name: "Alex",
            availability: UserAvailability(
                status: .networking,
                message: "Open to collaboration",
                expiresAt: Date(
                    timeIntervalSince1970: 2_000_000_000
                )
            )
        )

        let data = try codec.encode(profile)

        let decoded = try codec.decode(data)

        XCTAssertEqual(
            decoded.availability,
            profile.availability
        )
    }

    // MARK: - Compact Format

    func testCompactPayloadIsSmaller() throws {

        let profile = UserProfile(
            name: "Alex",
            profession: "Engineer",
            interests: ["Swift", "AI"],
            networkingGoals: [.startupOpportunity],
            networkingOfferings: [.technicalCofounding]
        )

        let original = try JSONEncoder().encode(profile)

        let compact = try codec.encode(profile)

        XCTAssertLessThan(
            compact.count,
            original.count
        )
    }

    // MARK: - Legacy Compatibility

    func testLegacyProfileDecoding() throws {

        let legacyJSON = """
        {
            "id": "A1234567-1234-1234-1234-123456789012",
            "name": "Alex",
            "profession": "Engineer",
            "bio": "",
            "interests": ["Swift"],
            "intents": ["professional"]
        }
        """

        let data = Data(legacyJSON.utf8)

        let decoded = try codec.decode(data)

        XCTAssertEqual(decoded.name, "Alex")

        XCTAssertEqual(decoded.profession, "Engineer")

        XCTAssertTrue(decoded.networkingGoals.isEmpty)

        XCTAssertTrue(decoded.networkingOfferings.isEmpty)
    }

    // MARK: - Unicode

    func testUnicodeProfileRoundTrip() throws {

        let profile = UserProfile(
            name: "বাংলাদেশ 🇧🇩",
            profession: "Engineer",
            bio: "你好 😀"
        )

        let data = try codec.encode(profile)

        let decoded = try codec.decode(data)

        XCTAssertEqual(profile, decoded)

        XCTAssertEqual(
            try codec.payloadSize(for: profile),
            data.count
        )
    }

    // MARK: - Invalid Profile

    func testInvalidProfileRejected() {

        let profile = UserProfile(name: "   ")

        XCTAssertThrowsError(
            try codec.encode(profile)
        ) { error in

            XCTAssertEqual(
                error as? BluetoothProfileCodecError,
                .invalidProfile
            )
        }
    }

    // MARK: - Oversized Profile

    func testOversizedProfileRejected() {

        let profile = UserProfile(
            name: "Alex",
            bio: String(
                repeating: "A",
                count: 600
            )
        )

        XCTAssertThrowsError(
            try codec.encode(profile)
        ) { error in

            guard let codecError =
                error as? BluetoothProfileCodecError,

                case .payloadTooLarge(
                    let actual,
                    let maximum
                ) = codecError else {

                XCTFail("Expected payloadTooLarge")

                return
            }

            XCTAssertGreaterThan(actual, maximum)

            XCTAssertEqual(maximum, 512)
        }
    }

    // MARK: - Invalid Data

    func testInvalidDataRejected() {

        let data = Data("Invalid JSON".utf8)

        XCTAssertThrowsError(
            try codec.decode(data)
        )
    }

    // MARK: - Unsupported Version

    func testUnsupportedVersionRejected() {

        let data = Data(
            #"{"v":999}"#.utf8
        )

        XCTAssertThrowsError(
            try codec.decode(data)
        ) { error in

            XCTAssertEqual(
                error as? BluetoothProfileCodecError,
                .unsupportedVersion(999)
            )
        }
    }

    // MARK: - Incoming Payload Limit

    func testOversizedIncomingPayloadRejected() {

        let data = Data(
            repeating: 65,
            count: 513
        )

        XCTAssertThrowsError(
            try codec.decode(data)
        )
    }

    // MARK: - Validation

    func testValidProfileValidation() {

        let profile = UserProfile(
            name: "Alex"
        )

        XCTAssertNil(
            codec.validate(profile)
        )
    }

    func testInvalidProfileValidation() {

        let profile = UserProfile()

        XCTAssertNotNil(
            codec.validate(profile)
        )
    }
    
    func testExactMaximumPayloadSize() throws {

        var profile = UserProfile(
            name: "Alex",
            bio: "A"
        )

        let initialSize = try codec.payloadSize(
            for: profile
        )

        let remaining =
            BluetoothProfileCodec.maximumPayloadSize
            - initialSize

        profile.bio += String(
            repeating: "A",
            count: remaining
        )

        let data = try codec.encode(profile)

        XCTAssertEqual(data.count, 512)

        XCTAssertEqual(
            try codec.decode(data),
            profile
        )
    }

    func testOneByteOverMaximumPayloadSize() throws {

        var profile = UserProfile(
            name: "Alex",
            bio: "A"
        )

        let initialSize = try codec.payloadSize(
            for: profile
        )

        let remaining =
            BluetoothProfileCodec.maximumPayloadSize
            - initialSize

        profile.bio += String(
            repeating: "A",
            count: remaining + 1
        )

        XCTAssertEqual(
            try codec.payloadSize(for: profile),
            513
        )

        XCTAssertThrowsError(
            try codec.encode(profile)
        )
    }
}
