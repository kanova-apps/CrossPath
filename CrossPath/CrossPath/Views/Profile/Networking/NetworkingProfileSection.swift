//
//  NetworkingProfileSection.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct NetworkingProfileSection: View {

    let profile: UserProfile

    private var goals: [NetworkingGoal] {

        NetworkingSelectionPolicy.normalizeGoals(
            profile.networkingGoals
        )
    }

    private var offerings: [NetworkingOffering] {

        NetworkingSelectionPolicy.normalizeOfferings(
            profile.networkingOfferings
        )
    }

    var body: some View {

        if !goals.isEmpty {

            goalsSection
        }

        if !offerings.isEmpty {

            offeringsSection
        }
    }

    // MARK: - Goals

    private var goalsSection: some View {

        Section {

            ForEach(goals) { goal in

                preferenceRow(
                    title: goal.title,
                    category: goal.category.title,
                    icon: goal.icon,
                    color: .teal
                )
            }

        } header: {

            Label(
                "Networking Goals",
                systemImage: "target"
            )
        }
    }

    // MARK: - Offerings

    private var offeringsSection: some View {

        Section {

            ForEach(offerings) { offering in

                preferenceRow(
                    title: offering.title,
                    category: offering.category.title,
                    icon: offering.icon,
                    color: .indigo
                )
            }

        } header: {

            Label(
                "What They Offer",
                systemImage: "hands.sparkles.fill"
            )

        } footer: {

            Text(
                "Networking preferences are self-declared."
            )
        }
    }

    // MARK: - Preference Row

    private func preferenceRow(
        title: String,
        category: String,
        icon: String,
        color: Color
    ) -> some View {

        HStack(spacing: 12) {

            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(color)
                .frame(width: 36, height: 36)
                .background(
                    color.opacity(0.1),
                    in: RoundedRectangle(cornerRadius: 8)
                )

            VStack(alignment: .leading, spacing: 4) {

                Text(title)
                    .font(.subheadline.weight(.medium))

                Text(category)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }
}
