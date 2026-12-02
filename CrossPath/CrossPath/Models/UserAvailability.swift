//
//  UserAvailability.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct UserAvailability:
    Codable,
    Equatable,
    Sendable {

    var status: AvailabilityStatus = .available

    var message: String = ""

    var expiresAt: Date?

    var isExpired: Bool {
        guard let expiresAt else {
            return false
        }

        return Date() >= expiresAt
    }

    var effectiveStatus: AvailabilityStatus {
        isExpired ? .busy : status
    }

    var effectiveMessage: String {
        isExpired ? "" : message
    }

    var isAvailable: Bool {
        effectiveStatus != .busy
    }
}

