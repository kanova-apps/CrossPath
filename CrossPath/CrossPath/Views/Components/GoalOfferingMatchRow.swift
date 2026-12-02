//
//  GoalOfferingMatchRow.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct GoalOfferingMatchRow: View {

    let match: GoalOfferingMatch

    let isOutgoing: Bool

    var body: some View {

        HStack(alignment: .top, spacing: 12) {

            iconView

            VStack(alignment: .leading, spacing: 8) {

                Text(match.goal.title)
                    .font(.subheadline.weight(.semibold))

                Text(offeringDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 6) {

                    Image(
                        systemName: match.isDirectMatch
                            ? "checkmark.circle.fill"
                            : "link"
                    )

                    Text(
                        match.isDirectMatch
                            ? "Direct alignment"
                            : "Related alignment"
                    )
                }
                .font(.caption2.weight(.medium))
                .foregroundStyle(tintColor)
            }

            Spacer(minLength: 4)

            Text("\(match.percentage)%")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tintColor)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Icon

    private var iconView: some View {

        Image(systemName: match.goal.icon)
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(tintColor)
            .frame(width: 40, height: 40)
            .background(
                tintColor.opacity(0.1),
                in: RoundedRectangle(cornerRadius: 10)
            )
    }

    // MARK: - Description

    private var offeringDescription: String {

        if isOutgoing {

            return "They offer: \(match.offering.title)"
        }

        return "You offer: \(match.offering.title)"
    }

    private var tintColor: Color {

        match.isDirectMatch
            ? .teal
            : .orange
    }
}
