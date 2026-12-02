//
//  GoalAlignmentView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct GoalAlignmentView: View {

    let result: GoalMatchResult

    var body: some View {

        VStack(alignment: .leading, spacing: 20) {

            headerView

            Divider()

            directionalScoresView

            if !result.outgoingMatches.isEmpty {

                Divider()

                outgoingMatchesView
            }

            if !result.incomingMatches.isEmpty {

                Divider()

                incomingMatchesView
            }

            disclaimerView
        }
        .padding(.vertical, 8)
    }

    // MARK: - Header

    private var headerView: some View {

        HStack(alignment: .center, spacing: 16) {

            ZStack {

                Circle()
                    .stroke(
                        Color.teal.opacity(0.12),
                        lineWidth: 7
                    )

                Circle()
                    .trim(
                        from: 0,
                        to: CGFloat(
                            min(max(result.overallScore, 0), 1)
                        )
                    )
                    .stroke(
                        Color.teal,
                        style: StrokeStyle(
                            lineWidth: 7,
                            lineCap: .round
                        )
                    )
                    .rotationEffect(.degrees(-90))

                Text("\(result.score)%")
                    .font(.title3.bold())
                    .foregroundStyle(.teal)
                    .contentTransition(.numericText())
            }
            .frame(width: 76, height: 76)
            .accessibilityLabel(
                "\(result.score) percent goal alignment"
            )

            VStack(alignment: .leading, spacing: 6) {

                Text("Goal Alignment")
                    .font(.headline)

                GoalAlignmentBadge(
                    alignment: result.alignment
                )

                Text(result.alignment.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
    }

    // MARK: - Directional Scores

    private var directionalScoresView: some View {

        VStack(alignment: .leading, spacing: 16) {

            scoreRow(
                title: "Your goals",
                icon: "arrow.up.right.circle.fill",
                score: result.outgoingScore,
                color: .teal
            )

            scoreRow(
                title: "Their goals",
                icon: "arrow.down.left.circle.fill",
                score: result.incomingScore,
                color: .indigo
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

                Text(
                    "\(Int((score * 100).rounded()))%"
                )
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color)
            }

            ProgressView(
                value: min(max(score, 0), 1)
            )
            .tint(color)
        }
    }

    // MARK: - Outgoing Matches

    private var outgoingMatchesView: some View {

        VStack(alignment: .leading, spacing: 12) {

            Label(
                "How they can help you",
                systemImage: "arrow.up.right.circle.fill"
            )
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.teal)

            ForEach(result.outgoingMatches) { match in

                GoalOfferingMatchRow(
                    match: match,
                    isOutgoing: true
                )
            }
        }
    }

    // MARK: - Incoming Matches

    private var incomingMatchesView: some View {

        VStack(alignment: .leading, spacing: 12) {

            Label(
                "How you can help them",
                systemImage: "arrow.down.left.circle.fill"
            )
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.indigo)

            ForEach(result.incomingMatches) { match in

                GoalOfferingMatchRow(
                    match: match,
                    isOutgoing: false
                )
            }
        }
    }

    // MARK: - Disclaimer

    private var disclaimerView: some View {

        Label(
            """
            Alignment is estimated from self-declared \
            networking goals and offerings. It does not \
            guarantee an opportunity or successful connection.
            """,
            systemImage: "info.circle"
        )
        .font(.caption2)
        .foregroundStyle(.secondary)
    }
}
