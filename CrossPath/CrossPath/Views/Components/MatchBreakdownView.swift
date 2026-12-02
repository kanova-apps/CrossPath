//
//  MatchBreakdownView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct MatchBreakdownView: View {

    let result: MatchResult

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            headerView

            Divider()

            breakdownView

            Divider()

            reasonsView
        }
        .padding(.vertical, 8)
    }

    // MARK: - Header

    private var headerView: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(
                        matchColor.opacity(0.15),
                        lineWidth: 8
                    )

                Circle()
                    .trim(
                        from: 0,
                        to: CGFloat(result.score) / 100
                    )
                    .stroke(
                        matchColor,
                        style: StrokeStyle(
                            lineWidth: 8,
                            lineCap: .round
                        )
                    )
                    .rotationEffect(.degrees(-90))

                Text("\(result.score)%")
                    .font(.title2.bold())
                    .foregroundStyle(matchColor)
            }
            .frame(width: 86, height: 86)
            .accessibilityLabel(
                "\(result.score) percent match"
            )

            VStack(alignment: .leading, spacing: 6) {
                Label(
                    result.level.title,
                    systemImage: result.level.icon
                )
                .font(.headline)
                .foregroundStyle(matchColor)

                Text(
                    "Based on your interests, goals and profile."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
    }

    // MARK: - Breakdown

    private var breakdownView: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Compatibility Breakdown")
                .font(.headline)

            scoreRow(
                title: "Shared Interests",
                icon: "star.fill",
                score: result.interestScore,
                color: .teal
            )

            scoreRow(
                title: "Connection Goals",
                icon: "person.2.fill",
                score: result.intentScore,
                color: .blue
            )

            scoreRow(
                title: "Professional Relevance",
                icon: "briefcase.fill",
                score: result.professionScore,
                color: .purple
            )

            scoreRow(
                title: "Profile Relevance",
                icon: "text.alignleft",
                score: result.biographyScore,
                color: .orange
            )
        }
    }

    private func scoreRow(
        title: String,
        icon: String,
        score: Double,
        color: Color
    ) -> some View {
        VStack(spacing: 8) {
            HStack {
                Label(title, systemImage: icon)
                    .font(.subheadline)

                Spacer()

                Text("\(Int((score * 100).rounded()))%")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(color)
            }

            ProgressView(
                value: min(max(score, 0), 1)
            )
            .tint(color)
        }
    }

    // MARK: - Reasons

    private var reasonsView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(
                "Why you match",
                systemImage: "sparkles"
            )
            .font(.headline)

            ForEach(result.reasons, id: \.self) { reason in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.teal)

                    Text(reason)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(
                            horizontal: false,
                            vertical: true
                        )
                }
            }
        }
    }

    // MARK: - Color

    private var matchColor: Color {
        switch result.level {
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
