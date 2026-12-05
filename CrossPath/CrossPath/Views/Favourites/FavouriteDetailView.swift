//
//  FavouriteDetailView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct FavouriteDetailView: View {

    @EnvironmentObject
    private var viewModel: DiscoveryViewModel

    @Environment(\.dismiss)
    private var dismiss

    let favourite: FavouriteProfile

    // MARK: - Computed Properties

    private var currentFavourite: FavouriteProfile {

        viewModel.favourite(for: favourite.id)
            ?? favourite
    }

    private var profile: UserProfile {

        currentFavourite.profile
    }

    private var isFavourite: Bool {

        viewModel.isFavourite(favourite.id)
    }

    private var isBlocked: Bool {

        viewModel.isBlocked(favourite.id)
    }

    private var matchColor: Color {

        currentFavourite.matchLevel.color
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

            savedInformationSection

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
                    isFavourite: isFavourite
                ) {

                    toggleFavourite()
                }

                ProfileSafetyMenu(profile: profile)
            }
        }
        .onChange(of: isBlocked) { _, blocked in

            if blocked {

                dismiss()
            }
        }
    }

    // MARK: - Profile

    private var profileSection: some View {

        Section {

            VStack(spacing: 10) {

                avatarView

                Text(profile.name)
                    .font(CrossPathTheme.Typography.screenTitle)
                    .multilineTextAlignment(.center)

                if !profile.profession.isEmpty {

                    Text(profile.profession)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                favouriteBadge
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical)
            .listRowBackground(Color.clear)
        }
    }

    // MARK: - Avatar

    private var avatarView: some View {

        Text(
            profile.initials.isEmpty
                ? "?"
                : profile.initials
        )
        .font(.largeTitle.bold())
        .foregroundStyle(Color(red: 0.25, green: 0.90, blue: 0.83))
        .frame(width: 100, height: 100)
        .background(

            CrossPathTheme.radarBackground,
            in: Circle()
        )
    }

    // MARK: - Favourite Badge

    private var favouriteBadge: some View {

        Label(
            isFavourite
                ? "Saved to Favourites"
                : "Not Saved",
            systemImage: isFavourite
                ? "heart.fill"
                : "heart"
        )
        .font(.caption.weight(.medium))
        .foregroundStyle(
            isFavourite
                ? Color.red
                : Color.secondary
        )
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(

            (isFavourite ? Color.red : Color.secondary)
                .opacity(0.1),

            in: Capsule()
        )
        .contentTransition(.identity)
    }

    // MARK: - Compatibility

    private var matchSection: some View {

        Section("Compatibility") {

            HStack(spacing: 16) {

                Text("\(currentFavourite.matchScore)%")
                    .font(.largeTitle.bold())
                    .monospacedDigit()
                    .foregroundStyle(matchColor)
                    .contentTransition(.identity)

                VStack(alignment: .leading, spacing: 5) {

                    Text(currentFavourite.matchLevel.title)
                        .font(.headline)

                    Text("Last recorded compatibility")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }
            .padding(.vertical, 8)
        }
    }

    // MARK: - Saved Information

    private var savedInformationSection: some View {

        Section("Saved Information") {

            LabeledContent {

                Text(
                    currentFavourite.savedAt,
                    format: .dateTime
                        .month(.abbreviated)
                        .day()
                        .year()
                )

            } label: {

                Label(
                    "Saved on",
                    systemImage: "heart"
                )
            }

            LabeledContent {

                Text(
                    currentFavourite.lastSeenAt,
                    format: .dateTime
                        .month(.abbreviated)
                        .day()
                        .year()
                )

            } label: {

                Label(
                    "Last seen",
                    systemImage: "clock"
                )
            }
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
                        systemImage: "star"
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
                Saved profile information may have changed \
                since your last encounter.
                """,
                systemImage: "info.circle"
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Actions

    private func toggleFavourite() {

        viewModel.toggleFavourite(currentFavourite)

        if !viewModel.isFavourite(favourite.id) {

            dismiss()
        }
    }
}
