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
        .padding(.vertical, 6)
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
        .frame(width: 44, height: 44)
        .background(
            CrossPathTheme.radarBackground,
            in: Circle()
        )
        .accessibilityHidden(true)
    }

    // MARK: - Information

    private var informationView: some View {

        VStack(alignment: .leading, spacing: 3) {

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

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) {
                    Text(encounter.lastEncounterAt, format: .relative(presentation: .numeric, unitsStyle: .abbreviated))
                    Text("·")
                    Text(encounter.encounterDescription)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(encounter.lastEncounterAt, format: .relative(presentation: .numeric, unitsStyle: .abbreviated))
                    Text(encounter.encounterDescription)
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Match Score

    private var matchScoreView: some View {

        VStack(spacing: 2) {
            ZStack {
                Circle().stroke(matchColor.opacity(0.15), lineWidth: 4)
                Circle()
                    .trim(from: 0, to: CGFloat(min(100, max(0, encounter.matchScore))) / 100)
                    .stroke(matchColor, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(encounter.matchScore)%")
                    .font(.caption.bold())
                    .monospacedDigit()
                    .foregroundStyle(matchColor)
            }
            .frame(width: 48, height: 48)
            Text("Match")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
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
