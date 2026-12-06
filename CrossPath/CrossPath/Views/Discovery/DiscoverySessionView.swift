//
//  DiscoverySessionView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct DiscoverySessionView: View {

    let session: DiscoverySession

    var body: some View {

        TimelineView(
            .periodic(from: .now, by: 1)
        ) { _ in

            VStack(alignment: .leading, spacing: 6) {

                sessionHeader

                if !session.duration.isUnlimited {

                    ProgressView(value: session.progress)
                        .accessibilityLabel("Discovery session progress")
                        .tint(sessionColor)
                        .animation(nil, value: session.progress)

                }
            }
            .padding(8)
            .background(
                sessionColor.opacity(0.08),
                in: RoundedRectangle(cornerRadius: 12)
            )
        }
        .transaction { transaction in
            transaction.animation = nil
            transaction.disablesAnimations = true
        }
    }

    // MARK: - Header

    private var sessionHeader: some View {

        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { sessionTimer; Spacer(minLength: 8); VStack(alignment: .trailing, spacing: 3) { durationBadge; expirationView } }
            VStack(alignment: .leading, spacing: 4) { sessionTimer; durationBadge; expirationView }
        }
    }

    private var sessionTimer: some View {
        HStack(spacing: 6) {

            Image(systemName: "timer")
                .font(.title2)
                .foregroundStyle(sessionColor)
                .frame(width: 36)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {

                Text(
                    session.duration.isUnlimited
                        ? "Discovery Session"
                        : "Time Remaining"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                
                Text(session.formattedRemainingTime)
                    .font(.title2.bold())
                    .monospacedDigit()
                    .foregroundStyle(sessionColor)
                    .contentTransition(.identity)
                    .fixedSize(horizontal: false, vertical: true)
            }

        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var durationBadge: some View {
            if session.duration.isUnlimited {

                Text(session.formattedElapsedTime)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)

            } else {

                Text(session.duration.shortTitle)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(sessionColor)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        sessionColor.opacity(0.12),
                        in: Capsule()
                    )
            }
    }

    // MARK: - Expiration

    @ViewBuilder
    private var expirationView: some View {

        if let expiresAt = session.expiresAt {

            HStack(spacing: 5) {

                Image(systemName: "clock")

                Text("Ends")

                Text(expiresAt, style: .time)
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Color

    private var sessionColor: Color {

        guard let remaining = session.remainingTime else {
            return Color(red: 0.47, green: 0.87, blue: 0.83)
        }

        switch remaining {

        case ...60:
            return .red

        case ...300:
            return .orange

        default:
            return Color(red: 0.47, green: 0.87, blue: 0.83)
        }
    }
}
