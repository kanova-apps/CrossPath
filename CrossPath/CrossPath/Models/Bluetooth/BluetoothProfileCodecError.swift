//
//  BluetoothProfileCodecError.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-02.
//

import Foundation

nonisolated enum BluetoothProfileCodecError:
    LocalizedError,
    Equatable,
    Sendable {

    case invalidProfile

    case encodingFailed

    case decodingFailed

    case unsupportedVersion(Int)

    case payloadTooLarge(
        actual: Int,
        maximum: Int
    )

    var errorDescription: String? {

        switch self {

        case .invalidProfile:

            return "Please enter a valid display name."

        case .encodingFailed:

            return "Unable to encode your profile."

        case .decodingFailed:

            return "Unable to decode the Bluetooth profile."

        case .unsupportedVersion(let version):

            return """
                Unsupported Bluetooth profile \
                version: \(version).
                """

        case .payloadTooLarge(let actual, let maximum):

            return """
                Your profile uses \(actual) bytes, \
                exceeding the Bluetooth limit of \
                \(maximum) bytes. Please shorten your \
                biography or interests.
                """
        }
    }
}
