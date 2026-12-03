//
//  NearbyUserRow.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct NearbyUserRow: View {

    let user: NearbyUser

    var goalAlignment: GoalAlignmentType = .none

    var body: some View {

        HStack(spacing: CrossPathTheme.Spacing.md) {

            avatar

            VStack(alignment: .leading, spacing: 5) {

                Text(user.profile.name)
                    .font(.headline)

                if !user.profile.profession.isEmpty {

                    Text(user.profile.profession)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Label(
                    user.proximity.title,
                    systemImage: "location.circle"
                )
                .font(.caption)
                .foregroundStyle(CrossPathTheme.accent)

                if goalAlignment != .none {

                    GoalAlignmentBadge(
                        alignment: goalAlignment
                    )
                }
            }

            Spacer()

            VStack(spacing: 4) {

                Text("\(user.matchScore)%")
                    .font(.headline)
                    .foregroundStyle(matchColor)
                    .contentTransition(.numericText())

                Text("Match")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(CrossPathTheme.Spacing.lg)
        .background(
            CrossPathTheme.surface
        )
        .clipShape(
            RoundedRectangle(cornerRadius: CrossPathTheme.Radius.card)
        )
    }

    // MARK: - Avatar

    private var avatar: some View {

        Text(user.profile.initials.isEmpty ? "?" : user.profile.initials)
            .font(.title3.bold())
            .foregroundStyle(.white)
            .frame(width: 56, height: 56)
            .background(
                LinearGradient(
                    colors: [CrossPathTheme.radarBackground, Color(red: 0.08, green: 0.28, blue: 0.32)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(Circle())
            .accessibilityHidden(true)
    }

    // MARK: - Match Color

    private var matchColor: Color {

        switch MatchLevel(score: user.matchScore) {

        case .excellent:
            return .green

        case .strong:
            return CrossPathTheme.accent

        case .good:
            return .blue

        case .moderate:
            return .orange

        case .low:
            return .secondary
        }
    }
}
