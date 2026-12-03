//
//  EncounterRow.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct EncounterRow: View {

    let encounter: Encounter

    var body: some View {

        HStack(spacing: CrossPathTheme.Spacing.md) {

            avatarView

            informationView

            Spacer(minLength: 8)

            matchScoreView
        }
        .padding(.vertical, CrossPathTheme.Spacing.md)
        .contentShape(Rectangle())
    }

    // MARK: - Avatar

    private var avatarView: some View {

        Text(
            encounter.profile.initials.isEmpty
                ? "?"
                : encounter.profile.initials
        )
        .font(.headline)
        .foregroundStyle(Color(red: 0.25, green: 0.90, blue: 0.83))
        .frame(width: 52, height: 52)
        .background(
            CrossPathTheme.radarBackground,
            in: Circle()
        )
        .accessibilityHidden(true)
    }

    // MARK: - Information

    private var informationView: some View {

        VStack(alignment: .leading, spacing: 5) {

            Text(encounter.profile.name)
                .font(.headline)
                .foregroundStyle(.primary)
                .lineLimit(1)

            if !encounter.profile.profession.isEmpty {

                Text(encounter.profile.profession)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            HStack(spacing: 4) {

                Image(systemName: "clock")

                Text(
                    encounter.lastEncounterAt,
                    style: .relative
                )

                Text("ago")
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            Label(
                encounter.encounterDescription,
                systemImage: "repeat"
            )
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Match Score

    private var matchScoreView: some View {

        VStack(spacing: 4) {

            Text("\(encounter.matchScore)%")
                .font(.headline.bold())
                .monospacedDigit()
                .foregroundStyle(matchColor)

            Text("Match")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(minWidth: 52)
        .padding(CrossPathTheme.Spacing.sm)
        .background(matchColor.opacity(0.09), in: RoundedRectangle(cornerRadius: CrossPathTheme.Radius.small))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(encounter.matchScore) percent match")
    }

    // MARK: - Color

    private var matchColor: Color {

        switch encounter.matchScore {

        case 90...100:
            return .green

        case 75..<90:
            return CrossPathTheme.accent

        case 60..<75:
            return .blue

        case 40..<60:
            return .orange

        default:
            return .secondary
        }
    }
}
