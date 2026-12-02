//
//  ConnectionTransportError.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-02.
//

import Foundation

nonisolated enum ConnectionTransportError:
    LocalizedError,
    Equatable,
    Sendable {

    case bluetoothUnavailable
    case discoveryInactive
    case peerUnavailable
    case characteristicUnavailable
    case invalidMessage
    case unsupportedVersion(Int)
    case encodingFailed
    case decodingFailed
    case payloadTooLarge(actual: Int, maximum: Int)
    case invalidFrame
    case identityMismatch
    case deliveryFailed
    case deliveryTimeout
    case cancelled

    var errorDescription: String? {

        switch self {

        case .bluetoothUnavailable:
            return "Bluetooth is unavailable."

        case .discoveryInactive:
            return "Discovery is not active."

        case .peerUnavailable:
            return "This person is no longer reachable."

        case .characteristicUnavailable:
            return "Connection requests are not supported by this device."

        case .invalidMessage:
            return "The connection message is invalid."

        case .unsupportedVersion(let version):
            return "Unsupported message version: \(version)."

        case .encodingFailed:
            return "Unable to encode the connection message."

        case .decodingFailed:
            return "Unable to decode the connection message."

        case .payloadTooLarge(let actual, let maximum):
            return "Message size \(actual) exceeds \(maximum) bytes."

        case .invalidFrame:
            return "Invalid Bluetooth message frame."

        case .identityMismatch:
            return "The message sender does not match the associated peer."

        case .deliveryFailed:
            return "Unable to deliver the connection message."

        case .deliveryTimeout:
            return "Connection message delivery timed out."

        case .cancelled:
            return "Connection message delivery was cancelled."
        }
    }
}
