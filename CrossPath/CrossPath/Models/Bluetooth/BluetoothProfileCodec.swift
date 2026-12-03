//
//  BluetoothProfileCodec.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-02.
//

import Foundation

nonisolated struct BluetoothProfileCodec: Sendable {

    // MARK: - Configuration

    static let maximumPayloadSize = 512

    // MARK: - Encode

    func encode(
        _ profile: UserProfile
    ) throws -> Data {

        guard ContentModerationService.allowsProfile(profile) else {
            throw ContentModerationError.objectionableContent
        }
        guard profile.isValid else {

            throw BluetoothProfileCodecError.invalidProfile
        }

        let data = try makePayloadData(profile)

        try validateSize(data)

        return data
    }

    // MARK: - Decode

    func decode(
        _ data: Data
    ) throws -> UserProfile {

        try validateSize(data)

        let decoder = JSONDecoder()

        let profile: UserProfile

        if let header = try? decoder.decode(
            VersionHeader.self,
            from: data
        ) {

            guard header.version ==
                    BluetoothProfilePayload.currentVersion else {

                throw BluetoothProfileCodecError
                    .unsupportedVersion(header.version)
            }

            do {

                let payload = try decoder.decode(
                    BluetoothProfilePayload.self,
                    from: data
                )

                profile = payload.makeProfile()

            } catch {

                throw BluetoothProfileCodecError.decodingFailed
            }

        } else {

            // Legacy UserProfile JSON format.

            do {

                profile = try decoder.decode(
                    UserProfile.self,
                    from: data
                )

            } catch {

                throw BluetoothProfileCodecError.decodingFailed
            }
        }

        guard ContentModerationService.allowsProfile(profile) else {
            throw ContentModerationError.objectionableContent
        }
        guard profile.isValid else {

            throw BluetoothProfileCodecError.invalidProfile
        }

        return profile
    }

    // MARK: - Payload Size

    func payloadSize(
        for profile: UserProfile
    ) throws -> Int {

        try makePayloadData(profile).count
    }

    // MARK: - Profile Validation

    func validate(
        _ profile: UserProfile
    ) -> String? {

        do {

            _ = try encode(profile)

            return nil

        } catch {

            return error.localizedDescription
        }
    }
}

// MARK: - Private Helpers

nonisolated private extension BluetoothProfileCodec {

    nonisolated struct VersionHeader: Decodable {

        let version: Int

        enum CodingKeys: String, CodingKey {

            case version = "v"
        }
    }

    func makePayloadData(
        _ profile: UserProfile
    ) throws -> Data {

        let payload = BluetoothProfilePayload(
            profile: profile
        )

        do {

            return try JSONEncoder().encode(payload)

        } catch {

            throw BluetoothProfileCodecError.encodingFailed
        }
    }

    func validateSize(
        _ data: Data
    ) throws {

        guard data.count <= Self.maximumPayloadSize else {

            throw BluetoothProfileCodecError.payloadTooLarge(
                actual: data.count,
                maximum: Self.maximumPayloadSize
            )
        }
    }
}
