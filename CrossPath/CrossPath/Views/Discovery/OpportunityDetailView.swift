//
//  OpportunityDetailView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct OpportunityDetailView: View {

    @EnvironmentObject private var viewModel:
        DiscoveryViewModel

    @Environment(\.dismiss) private var dismiss

    let opportunity: ConnectionOpportunity

    // MARK: - Computed Properties

    private var nearbyUser: NearbyUser? {

        guard viewModel.isDiscovering,

              !viewModel.isBlocked(
                  opportunity.profile.id
              ) else {

            return nil
        }

        return viewModel.nearbyUsers.first {

            $0.profile.id == opportunity.profile.id
        }
    }

    private var currentOpportunity: ConnectionOpportunity? {

        guard let nearbyUser else {

            return nil
        }

        return viewModel.opportunities(
            for: nearbyUser
        ).first {

            $0.id == opportunity.id
        }
    }

    // MARK: - Body

    var body: some View {

        Group {

            if let currentOpportunity,
               let nearbyUser {

                List {

                    headerSection(currentOpportunity)

                    compatibilitySection(currentOpportunity)

                    explanationSection(currentOpportunity)

                    profileSection(nearbyUser)

                    conversationSection(currentOpportunity)

                    disclaimerSection
                }

            } else {

                unavailableView
            }
        }
        .navigationTitle("Opportunity")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {

            ToolbarItem(placement: .topBarTrailing) {

                Button("Done") {

                    dismiss()
                }
            }
        }
    }

    // MARK: - Header

    private func headerSection(
        _ opportunity: ConnectionOpportunity
    ) -> some View {

        Section {

            VStack(spacing: 14) {

                Image(systemName: opportunity.icon)
                    .font(.system(size: 32, weight: .medium))
                    .foregroundStyle(.teal)
                    .frame(width: 76, height: 76)
                    .background(
                        Color.teal.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 22)
                    )

                Text(opportunity.title)
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)

                Text(opportunity.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Label(
                    "Potential Opportunity",
                    systemImage: "sparkles"
                )
                .font(.caption.weight(.medium))
                .foregroundStyle(.teal)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
        }
    }

    // MARK: - Compatibility

    private func compatibilitySection(
        _ opportunity: ConnectionOpportunity
    ) -> some View {

        Section("Compatibility") {

            HStack(spacing: 16) {

                scoreView(
                    title: "Opportunity",
                    score: opportunity.opportunityScore,
                    color: .purple
                )

                Divider()

                scoreView(
                    title: "Profile Match",
                    score: opportunity.matchScore,
                    color: .teal
                )
            }
            .padding(.vertical, 12)
        }
    }

    private func scoreView(
        title: String,
        score: Int,
        color: Color
    ) -> some View {

        VStack(spacing: 6) {

            Text("\(score)%")
                .font(.largeTitle.bold())
                .foregroundStyle(color)
                .contentTransition(.numericText())

            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Explanation

    private func explanationSection(
        _ opportunity: ConnectionOpportunity
    ) -> some View {

        Section("Why This Opportunity") {

            Label(
                opportunity.explanation,
                systemImage: "lightbulb.fill"
            )
            .font(.subheadline)
            .foregroundStyle(.primary)

            if let nearbyUser,

               let explanation =
                    viewModel.matchExplanation(for: nearbyUser) {

                ForEach(explanation.explanations) { item in

                    MatchExplanationRow(
                        explanation: item
                    )
                }
            }
        }
    }

    // MARK: - Profile

    private func profileSection(
        _ user: NearbyUser
    ) -> some View {

        Section("Potential Connection") {

            NavigationLink {

                NearbyProfileView(user: user)
                    .environmentObject(viewModel)

            } label: {

                HStack(spacing: 12) {

                    Text(user.profile.initials)
                        .font(.headline)
                        .foregroundStyle(.teal)
                        .frame(width: 48, height: 48)
                        .background(
                            Color.teal.opacity(0.12),
                            in: Circle()
                        )

                    VStack(alignment: .leading, spacing: 4) {

                        Text(user.profile.name)
                            .font(.headline)

                        Text(user.profile.profession)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        Text("View Profile")
                            .font(.caption)
                            .foregroundStyle(.teal)
                    }
                }
            }
        }
    }

    // MARK: - Conversation

    @ViewBuilder
    private func conversationSection(
        _ opportunity: ConnectionOpportunity
    ) -> some View {

        if let starter = opportunity.conversationStarter,

           !starter.isEmpty {

            Section("Start a Conversation") {

                ConversationStarterView(
                    message: starter
                )
            }
        }
    }

    // MARK: - Disclaimer

    private var disclaimerSection: some View {

        Section {

            Label(
                """
                This opportunity is an estimated suggestion \
                based on profile compatibility. It does not \
                represent a confirmed offer or commitment.
                """,
                systemImage: "info.circle"
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Unavailable

    private var unavailableView: some View {

        ContentUnavailableView {

            Label(
                "Opportunity Unavailable",
                systemImage: "person.crop.circle.badge.questionmark"
            )

        } description: {

            Text(
                """
                This opportunity is no longer available \
                or is being recalculated.
                """
            )

        } actions: {

            Button("Done") {

                dismiss()
            }
            .buttonStyle(.borderedProminent)
            .tint(.teal)
        }
    }
}
