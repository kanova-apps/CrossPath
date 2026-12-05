//
//  EncounterDetailView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct EncounterDetailView: View {

    @EnvironmentObject
    private var viewModel: DiscoveryViewModel

    @Environment(\.dismiss)
    private var dismiss
    
    let encounter: Encounter

    private var currentEncounter: Encounter {
        viewModel.encounter(for: encounter.id)
            ?? encounter
    }

    private var profile: UserProfile {
        currentEncounter.profile
    }

    // MARK: - Body

    var body: some View {

        List {

            profileSection

            if viewModel.connectionsEnabled, !viewModel.isBlocked(profile.id),
               viewModel.connectionRelationship(for: profile.id) == .connected {
                Section {
                    ConnectionProfileActions(profile: profile, connectedOnly: true)
                }
            }

            matchSection

            encounterHistorySection

            aboutSection

            interestsSection

            intentsSection

            privacySection
        }
        .listStyle(.insetGrouped)
        .tint(CrossPathTheme.accent)
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {

            ToolbarItemGroup(placement: .topBarTrailing) {

                FavouriteButton(
                    isFavourite: viewModel.isFavourite(
                        currentEncounter.id
                    )
                ) {

                    viewModel.toggleFavourite(
                        currentEncounter
                    )
                }

                ProfileSafetyMenu(profile: profile)
            }
        }
        .onChange(
            of: viewModel.isBlocked(profile.id)
        ) { _, isBlocked in

            if isBlocked {

                dismiss()
            }
        }
    }

    // MARK: - Profile

    private var profileSection: some View {

        Section {

            VStack(spacing: 12) {

                Text(
                    profile.initials.isEmpty
                        ? "?"
                        : profile.initials
                )
                .font(.largeTitle.bold())
                .foregroundStyle(Color(red: 0.25, green: 0.90, blue: 0.83))
                .frame(width: 84, height: 84)
                .background(
                    CrossPathTheme.radarBackground,
                    in: Circle()
                )

                Text(profile.name)
                    .font(CrossPathTheme.Typography.screenTitle)
                    .multilineTextAlignment(.center)

                if !profile.profession.isEmpty {

                    Text(profile.profession)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Label(
                    "Previously encountered",
                    systemImage: "clock.arrow.circlepath"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    Color.secondary.opacity(0.1),
                    in: Capsule()
                )
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
    }

    // MARK: - Match

    private var matchSection: some View {

        Section {

            HStack(spacing: 16) {

                Text("\(currentEncounter.matchScore)%")
                    .font(.largeTitle.bold())
                    .monospacedDigit()
                    .foregroundStyle(CrossPathTheme.accent)

                VStack(alignment: .leading, spacing: 5) {

                    Text(
                        currentEncounter.matchLevel.title
                    )
                    .font(.headline)

                    Text("Last observed compatibility")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }
            .padding(.vertical, 8)

        } header: {

            Text("Compatibility")
        }
    }

    // MARK: - Encounter History

    private var encounterHistorySection: some View {

        Section("Encounter History") {

            LabeledContent("First encountered") {

                Text(
                    currentEncounter.firstEncounterAt,
                    format: .dateTime
                        .month(.abbreviated)
                        .day()
                        .year()
                )
            }

            LabeledContent("Last encountered") {

                Text(
                    currentEncounter.lastEncounterAt,
                    format: .dateTime
                        .month(.abbreviated)
                        .day()
                        .year()
                )
            }

            LabeledContent(
                "Total encounters",
                value: "\(currentEncounter.encounterCount)"
            )

            LabeledContent(
                "Highest match",
                value: "\(currentEncounter.strongestMatchScore)%"
            )
        }
    }

    // MARK: - About

    @ViewBuilder
    private var aboutSection: some View {

        if !profile.bio.isEmpty {

            Section("About") {

                Text(profile.bio)
                    .font(.body)
            }
        }
    }

    // MARK: - Interests

    @ViewBuilder
    private var interestsSection: some View {

        if !profile.interests.isEmpty {

            Section("Interests") {

                ForEach(
                    Array(profile.interests.enumerated()),
                    id: \.offset
                ) { _, interest in

                    Label(
                        interest,
                        systemImage: "sparkle"
                    )
                }
            }
        }
    }

    // MARK: - Connection Intents

    @ViewBuilder
    private var intentsSection: some View {

        if !profile.intents.isEmpty {

            Section("Looking For") {

                ForEach(profile.intents) { intent in

                    Label(
                        intent.title,
                        systemImage: intent.icon
                    )
                }
            }
        }
    }

    // MARK: - Privacy

    private var privacySection: some View {

        Section {

            Label(
                """
                This profile was saved during your last \
                encounter. Information may have changed.
                """,
                systemImage: "info.circle"
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}
