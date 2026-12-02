//
//  PendingConnectionMessage.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-02.
//

import Foundation

nonisolated struct PendingConnectionMessage:
    Identifiable,
    Codable,
    Equatable,
    Sendable {

    let message: ConnectionMessage

    let queuedAt: Date

    var attemptCount: Int

    var lastAttemptAt: Date?

    var nextAttemptAt: Date

    let expiresAt: Date

    var id: UUID {
        message.id
    }

    init(
        message: ConnectionMessage,
        queuedAt: Date = .now,
        expiresAt: Date? = nil
    ) {

        self.message = message
        self.queuedAt = queuedAt
        self.attemptCount = 0
        self.lastAttemptAt = nil
        self.nextAttemptAt = queuedAt

        self.expiresAt = expiresAt
            ?? message.expiresAt
            ?? queuedAt.addingTimeInterval(
                ConnectionPolicy.requestExpiration
            )
    }

    var hasExhaustedRetries: Bool {

        attemptCount >=
            1 + ConnectionPolicy.maximumDeliveryRetries
    }

    func isExpired(at date: Date = .now) -> Bool {

        date >= expiresAt
    }

    func canAttempt(at date: Date = .now) -> Bool {

        !isExpired(at: date) &&
        !hasExhaustedRetries &&
        date >= nextAttemptAt
    }

    mutating func recordAttempt(at date: Date = .now) {

        attemptCount += 1

        lastAttemptAt = date

        nextAttemptAt = date.addingTimeInterval(
            ConnectionPolicy.deliveryTimeout +
            ConnectionPolicy.retryInterval
        )
    }
}
