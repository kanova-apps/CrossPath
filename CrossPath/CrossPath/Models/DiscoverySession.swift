//
//  DiscoverySession.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct DiscoverySession:
    Identifiable,
    Equatable,
    Sendable {

    let id: UUID

    let duration: DiscoveryDuration

    let startedAt: Date

    // MARK: - Initialization

    init(
        duration: DiscoveryDuration,
        startedAt: Date = .now
    ) {
        self.id = UUID()
        self.duration = duration
        self.startedAt = startedAt
    }

    // MARK: - Expiration

    var expiresAt: Date? {
        guard let interval = duration.timeInterval else {
            return nil
        }

        return startedAt.addingTimeInterval(interval)
    }

    var isExpired: Bool {
        guard let expiresAt else {
            return false
        }

        return Date.now >= expiresAt
    }

    // MARK: - Time

    var elapsedTime: TimeInterval {
        max(
            0,
            Date.now.timeIntervalSince(startedAt)
        )
    }

    var remainingTime: TimeInterval? {
        guard let expiresAt else {
            return nil
        }

        return max(
            0,
            expiresAt.timeIntervalSinceNow
        )
    }

    // MARK: - Progress

    var progress: Double {
        guard let total = duration.timeInterval,
              let remainingTime,
              total > 0 else {
            return 1
        }

        return min(
            1,
            max(0, remainingTime / total)
        )
    }

    // MARK: - Formatted Time

    var formattedRemainingTime: String {
        guard let remainingTime else {
            return "Unlimited"
        }

        return format(remainingTime)
    }

    var formattedElapsedTime: String {
        format(elapsedTime)
    }

    private func format(
        _ interval: TimeInterval
    ) -> String {

        let seconds = max(
            0,
            Int(ceil(interval))
        )

        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        let remainingSeconds = seconds % 60

        if hours > 0 {
            return String(
                format: "%02d:%02d:%02d",
                hours,
                minutes,
                remainingSeconds
            )
        }

        return String(
            format: "%02d:%02d",
            minutes,
            remainingSeconds
        )
    }
}
