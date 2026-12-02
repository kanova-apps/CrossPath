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

        HStack(spacing: 14) {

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
                .foregroundStyle(.teal)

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
        .padding(16)
        .background(
            Color.secondary.opacity(0.07)
        )
        .clipShape(
            RoundedRectangle(cornerRadius: 16)
        )
    }

    // MARK: - Avatar

    private var avatar: some View {

        Text(user.profile.initials)
            .font(.title3.bold())
            .foregroundStyle(.white)
            .frame(width: 56, height: 56)
            .background(
                LinearGradient(
                    colors: [.teal, .blue],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(Circle())
    }

    // MARK: - Match Color

    private var matchColor: Color {

        switch MatchLevel(score: user.matchScore) {

        case .excellent:
            return .green

        case .strong:
            return .teal

        case .good:
            return .blue

        case .moderate:
            return .orange

        case .low:
            return .secondary
        }
    }
}
