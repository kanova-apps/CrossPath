//
//  ProfileCompletionView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct ProfileCompletionView: View {

    let result: ProfileCompletionResult

    @State private var isExpanded = false

    private var progressColor: Color {
        result.isComplete ? Color(red: 0.47, green: 0.87, blue: 0.83) : Color(red: 1, green: 0.73, blue: 0.35)
    }

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {

            headerView

            if !result.isComplete {

                Divider()

                suggestionsView
            }
        }
        .foregroundStyle(Color.white)
        .padding(.vertical, 2)
    }

    // MARK: - Header

    private var headerView: some View {
        HStack(spacing: 12) {

            progressRing

            VStack(alignment: .leading, spacing: 6) {

                Text("Profile Strength")
                    .font(.headline)

                Label(
                    result.level.title,
                    systemImage: result.level.icon
                )
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(progressColor)

                Text(result.level.message)
                    .font(.caption)
                    .foregroundStyle(Color.white.opacity(0.72))
                    .fixedSize(
                        horizontal: false,
                        vertical: true
                    )
            }

            Spacer(minLength: 0)
        }
    }

    // MARK: - Progress Ring

    private var progressRing: some View {
        ZStack {

            Circle()
                .stroke(
                    progressColor.opacity(0.15),
                    lineWidth: 8
                )

            Circle()
                .trim(
                    from: 0,
                    to: CGFloat(result.progress)
                )
                .stroke(
                    progressColor,
                    style: StrokeStyle(
                        lineWidth: 8,
                        lineCap: .round
                    )
                )
                .rotationEffect(.degrees(-90))

            VStack(spacing: 2) {

                Text("\(result.score)%")
                    .font(.title2.bold())
                    .monospacedDigit()
                    .foregroundStyle(progressColor)

                Text("Complete")
                    .font(.system(size: 9))
                    .foregroundStyle(Color.white.opacity(0.72))
            }
        }
        .frame(width: 78, height: 78)
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.3),
            value: result.score
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Profile completion")
        .accessibilityValue("\(result.score) percent")
    }

    // MARK: - Suggestions

    private var suggestionsView: some View {
        VStack(alignment: .leading, spacing: 0) {

            Button {
                var transaction = Transaction(animation: nil)
                transaction.disablesAnimations = true

                withTransaction(transaction) {
                    isExpanded.toggle()
                }
                
            } label: {
                HStack(spacing: 12) {

                    VStack(alignment: .leading, spacing: 4) {

                        Text("Improve Your Profile")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.white)

                        if let suggestion = result.nextSuggestion {
                            Text(suggestion.suggestion)
                                .font(.caption)
                                .foregroundStyle(Color.white.opacity(0.72))
                        }
                    }

                    Spacer(minLength: 8)

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.white.opacity(0.72))
                        .rotationEffect(
                            .degrees(isExpanded ? 90 : 0)
                        )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(
                isExpanded ? "Expanded" : "Collapsed"
            )

            if isExpanded {
                VStack(spacing: 12) {
                    ForEach(ProfileCompletionItem.allCases) { item in
                        completionRow(item)
                    }
                }
                .padding(.top, 16)
                .transition(.identity)
            }
        }
    }
    /*private var suggestionsView: some View {
        DisclosureGroup(
            isExpanded: $isExpanded
        ) {

            VStack(spacing: 12) {

                ForEach(ProfileCompletionItem.allCases) { item in

                    completionRow(item)
                }
            }
            .padding(.top, 14)

        } label: {

            VStack(alignment: .leading, spacing: 4) {

                Text("Improve Your Profile")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.white)

                Text(
                    result.missingItems.count == 1
                        ? "1 item remaining"
                        : "\(result.missingItems.count) items remaining"
                )
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.72))
            }
        }
        .tint(.teal)
    }*/

    // MARK: - Completion Row

    private func completionRow(
        _ item: ProfileCompletionItem
    ) -> some View {

        let isCompleted =
            result.completedItems.contains(item)

        return HStack(spacing: 10) {

            Image(
                systemName: isCompleted
                    ? "checkmark.circle.fill"
                    : "circle"
            )
            .foregroundStyle(
                isCompleted
                    ? progressColor
                    : Color.white.opacity(0.72)
            )

            VStack(alignment: .leading, spacing: 3) {

                Text(item.title)
                    .font(.subheadline)

                if !isCompleted {

                    Text(item.suggestion)
                        .font(.caption2)
                        .foregroundStyle(Color.white.opacity(0.72))
                }
            }

            Spacer(minLength: 8)

            if !isCompleted {

                Text("+\(item.weight)%")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(progressColor)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(
            isCompleted ? "Completed" : "Incomplete"
        )
    }
}
