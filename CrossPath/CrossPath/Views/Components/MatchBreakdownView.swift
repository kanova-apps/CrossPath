//
//  MatchBreakdownView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct MatchBreakdownView: View {

    let result: MatchResult

    var hybridResult: HybridMatchResult? = nil

    private var score: Int {

        hybridResult?.score ?? result.score
    }

    private var level: MatchLevel {

        MatchLevel(score: score)
    }

    private var isIntelligentMatch: Bool {

        hybridResult != nil
    }
    
    var body: some View {

        VStack(alignment: .leading, spacing: 20) {

            headerView

            Divider()

            if let hybridResult {

                intelligentBreakdownView(
                    hybridResult
                )

                Divider()
            }

            breakdownView

            if hybridResult == nil {

                Divider()

                reasonsView
            }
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
                        to: CGFloat(score) / 100
                    )
                    .stroke(
                        matchColor,
                        style: StrokeStyle(
                            lineWidth: 8,
                            lineCap: .round
                        )
                    )
                    .rotationEffect(.degrees(-90))

                Text("\(score)%")
                    .font(.title2.bold())
                    .foregroundStyle(matchColor)
                    .contentTransition(.numericText())
            }
            .frame(width: 86, height: 86)
            .accessibilityLabel(
                "\(score) percent match"
            )

            VStack(alignment: .leading, spacing: 6) {

                Label(
                    level.title,
                    systemImage: level.icon
                )
                .font(.headline)
                .foregroundStyle(matchColor)

                if isIntelligentMatch {

                    Label(
                        "Intelligent compatibility",
                        systemImage: "sparkles"
                    )
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.teal)
                }

                Text(
                    isIntelligentMatch
                        ? "Based on your interests, goals and professional relevance."
                        : "Based on your interests, goals and profile."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
    }
    
    // MARK: - Intelligent Breakdown

    private func intelligentBreakdownView(
        _ result: HybridMatchResult
    ) -> some View {

        VStack(alignment: .leading, spacing: 16) {

            Label(
                "Intelligent Matching",
                systemImage: "sparkles"
            )
            .font(.headline)

            scoreRow(
                title: "Rule-based Compatibility",
                icon: "person.2.fill",
                score: Double(result.ruleBasedScore) / 100,
                color: .teal
            )

            scoreRow(
                title: "Semantic Similarity",
                icon: "brain",
                score: result.semanticResult.overallScore,
                color: .blue
            )

            scoreRow(
                title: "Complementary Roles",
                icon: "briefcase.fill",
                score: result.complementaryResult.score,
                color: .purple
            )

            if result.hasGoalAlignment {

                scoreRow(
                    title: "Networking Goal Alignment",
                    icon: "target",
                    score: result.goalResult.overallScore,
                    color: .green
                )
            }

            if result.hasSemanticContribution ||
                result.hasComplementaryContribution ||
                result.hasGoalContribution {

                Divider()

                contributionView(result)
            }

            Text(
                """
                These signals are combined to estimate \
                compatibility. They are not probabilities.
                """
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
    
    // MARK: - Score Contributions

    private func contributionView(
        _ result: HybridMatchResult
    ) -> some View {

        VStack(alignment: .leading, spacing: 10) {

            Text("Compatibility Contributions")
                .font(.subheadline.weight(.semibold))

            if result.hasSemanticContribution {

                contributionRow(
                    title: "Semantic similarity",
                    value: result.semanticBonus,
                    color: .blue
                )
            }

            if result.hasComplementaryContribution {

                contributionRow(
                    title: "Complementary expertise",
                    value: result.complementaryBonus,
                    color: .purple
                )
            }

            if result.hasGoalContribution {

                contributionRow(
                    title: "Networking goal alignment",
                    value: result.goalBonus,
                    color: .green
                )
            }
        }
    }

    private func contributionRow(
        title: String,
        value: Double,
        color: Color
    ) -> some View {

        HStack {

            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Spacer()

            Text(
                "+\(value, specifier: "%.1f") pts"
            )
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(color)
        }
    }

    // MARK: - Breakdown

    private var breakdownView: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(
                isIntelligentMatch
                    ? "Rule-based Breakdown"
                    : "Compatibility Breakdown"
            )
            .font(.headline)

            scoreRow(
                title: "Shared Interests",
                icon: "star.fill",
                score: result.interestScore,
                color: .teal
            )

            scoreRow(
                title: "Shared Connection Intents",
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

        switch level {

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
