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

            tags(goals.map { (title: $0.title, icon: $0.icon) }, color: .teal)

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

            tags(offerings.map { (title: $0.title, icon: $0.icon) }, color: .indigo)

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

    private func tags(_ items: [(title: String, icon: String)], color: Color) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 6, alignment: .leading)], alignment: .leading, spacing: 6) {
            ForEach(items.indices, id: \.self) { index in
                Label(items[index].title, systemImage: items[index].icon)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(color)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 4)
    }
}
