//
//  MatchExplanationRow.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct MatchExplanationRow: View {

    let explanation: MatchExplanation

    // MARK: - Body

    var body: some View {

        HStack(alignment: .top, spacing: 12) {

            iconView

            VStack(alignment: .leading, spacing: 4) {

                Text(explanation.title)
                    .font(.subheadline.weight(.semibold))

                Text(explanation.message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(
                        horizontal: false,
                        vertical: true
                    )
            }

            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Icon

    private var iconView: some View {

        Image(systemName: explanation.icon)
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(tintColor)
            .frame(width: 40, height: 40)
            .background(
                tintColor.opacity(0.12),
                in: RoundedRectangle(cornerRadius: 12)
            )
            .accessibilityHidden(true)
    }

    // MARK: - Color

    private var tintColor: Color {

        switch explanation.type {

        case .sharedInterests:
            return .pink

        case .sharedIntents:
            return .teal

        case .semanticInterests:
            return .blue

        case .semanticProfession:
            return .indigo

        case .semanticBiography:
            return .cyan

        case .complementaryRoles:
            return .purple

        case .mutualGoalAlignment:
            return .green

        case .outgoingGoalAlignment:
            return .teal

        case .incomingGoalAlignment:
            return .indigo

        case .general:
            return .secondary
        }
    }
}
