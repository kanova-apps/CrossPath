//
//  NetworkingPreferencesSection.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct NetworkingPreferencesSection: View {

    @Binding var goals: [NetworkingGoal]

    @Binding var offerings: [NetworkingOffering]

    // MARK: - Body

    var body: some View {

        Section {

            goalsRow

            offeringsRow

        } header: {

            Text("Networking Preferences")

        } footer: {

            Text(
                """
                Help CrossPath find meaningful connections \
                based on what you need and what you can offer.
                """
            )
        }
    }

    // MARK: - Goals

    private var goalsRow: some View {

        NavigationLink {

            NetworkingGoalSelectionView(
                selectedGoals: $goals
            )

        } label: {

            preferenceRow(
                title: "Looking for",
                icon: "target",
                color: .teal,
                selections: goals.map { (title: $0.title, icon: $0.icon) },
                maximum:
                    NetworkingSelectionPolicy.maximumGoals,
                placeholder: "Select your networking goals"
            )
        }
    }

    // MARK: - Offerings

    private var offeringsRow: some View {

        NavigationLink {

            NetworkingOfferingSelectionView(
                selectedOfferings: $offerings
            )

        } label: {

            preferenceRow(
                title: "What I offer",
                icon: "hands.sparkles.fill",
                color: .indigo,
                selections: offerings.map { (title: $0.title, icon: $0.icon) },
                maximum:
                    NetworkingSelectionPolicy.maximumOfferings,
                placeholder: "Select what you can offer"
            )
        }
    }

    // MARK: - Preference Row

    private func preferenceRow(
        title: String,
        icon: String,
        color: Color,
        selections: [(title: String, icon: String)],
        maximum: Int,
        placeholder: String
    ) -> some View {

        VStack(
            alignment: .leading,
            spacing: 10
        ) {

            HStack(spacing: 10) {

                Image(systemName: icon)
                    .font(.system(size: 18))
                    .foregroundStyle(color)
                    .frame(width: 30)

                Text(title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)

                Spacer()

                Text("\(selections.count)/\(maximum)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if selections.isEmpty {

                Text(placeholder)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

            } else {

                selectionSummary(
                    selections,
                    color: color
                )
            }
        }
        .padding(.vertical, 6)
    }

    // MARK: - Selection Summary

    private func selectionSummary(
        _ selections: [(title: String, icon: String)],
        color: Color
    ) -> some View {

        LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 6, alignment: .leading)], alignment: .leading, spacing: 6) {
                ForEach(selections.indices, id: \.self) { index in
                    Label(selections[index].title, systemImage: selections[index].icon)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(color)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
                        .fixedSize(horizontal: false, vertical: true)
                }
        }
    }
}
