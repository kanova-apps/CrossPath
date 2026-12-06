//
//  FavouritesView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct FavouritesView: View {

    @EnvironmentObject
    private var viewModel: DiscoveryViewModel

    @State private var searchText = ""

    @State private var sortOption: SortOption = .recentlySaved

    @State private var showClearConfirmation = false

    // MARK: - Sort Option

    private enum SortOption:
        String,
        CaseIterable,
        Identifiable {

        case recentlySaved = "Recently Saved"

        case highestMatch = "Highest Match"

        case recentlySeen = "Recently Seen"

        case alphabetical = "Alphabetical"

        var id: String {
            rawValue
        }

        var icon: String {

            switch self {

            case .recentlySaved:
                "bookmark"

            case .highestMatch:
                "sparkles"

            case .recentlySeen:
                "clock"

            case .alphabetical:
                "textformat.abc"
            }
        }
    }

    // MARK: - Body

    var body: some View {

        Group {

            if viewModel.favourites.isEmpty {

                emptyStateView

            } else {

                favouritesList
            }
        }
        .navigationTitle("Favourites")
        .navigationBarTitleDisplayMode(.large)
        .searchable(
            text: $searchText,
            prompt: "Search favourites"
        )
        .toolbar {

            ToolbarItem(placement: .topBarTrailing) {

                optionsMenu
            }
        }
        .confirmationDialog(
            "Clear All Favourites?",
            isPresented: $showClearConfirmation,
            titleVisibility: .visible
        ) {

            Button(
                "Clear All Favourites",
                role: .destructive
            ) {

                viewModel.clearFavourites()
            }

            Button("Cancel", role: .cancel) {}

        } message: {

            Text(
                """
                This removes all saved favourites from \
                your device. Your encounter history \
                will not be affected.
                """
            )
        }
    }

    // MARK: - Filtering

    private var filteredFavourites: [FavouriteProfile] {

        let query = searchText.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        let filtered = viewModel.favourites.filter {

            favourite in

            guard !viewModel.isBlocked(favourite.id) else {
                return false
            }

            guard !query.isEmpty else {
                return true
            }

            let profile = favourite.profile

            return profile.name
                .localizedCaseInsensitiveContains(query)

            || profile.profession
                .localizedCaseInsensitiveContains(query)

            || profile.interests.contains {

                $0.localizedCaseInsensitiveContains(query)
            }
        }

        return sortedFavourites(filtered)
    }

    // MARK: - Sorting

    private func sortedFavourites(
        _ favourites: [FavouriteProfile]
    ) -> [FavouriteProfile] {

        favourites.sorted { lhs, rhs in

            switch sortOption {

            case .recentlySaved:

                return lhs.savedAt > rhs.savedAt

            case .highestMatch:

                if lhs.matchScore == rhs.matchScore {

                    return lhs.savedAt > rhs.savedAt
                }

                return lhs.matchScore > rhs.matchScore

            case .recentlySeen:

                return lhs.lastSeenAt > rhs.lastSeenAt

            case .alphabetical:

                let comparison = lhs.profile.name
                    .localizedCaseInsensitiveCompare(
                        rhs.profile.name
                    )

                if comparison == .orderedSame {

                    return lhs.id.uuidString
                        < rhs.id.uuidString
                }

                return comparison == .orderedAscending
            }
        }
    }

    // MARK: - Favourites List

    private var favouritesList: some View {

        List {

            if searchText.isEmpty {

                Section {

                    statisticsView
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                }
            }

            if filteredFavourites.isEmpty {

                ContentUnavailableView.search(
                    text: searchText
                )

            } else {

                favouritesSection
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(12)
        .tint(CrossPathTheme.accent)
        .transaction { transaction in

            transaction.animation = nil

            transaction.disablesAnimations = true
        }
    }

    // MARK: - Favourites Section

    private var favouritesSection: some View {

        Section {

            ForEach(filteredFavourites) { favourite in

                favouriteRow(favourite)
            }

        } header: {

            HStack {

                Text("Saved Profiles")

                Spacer()

                Text(sortOption.rawValue)
                    .font(.caption2)
            }
        }
    }

    // MARK: - Favourite Row

    private func favouriteRow(
        _ favourite: FavouriteProfile
    ) -> some View {

        NavigationLink {

            FavouriteDetailView(
                favourite: favourite
            )

        } label: {

            FavouriteRow(
                favourite: favourite
            )
        }
        .swipeActions(
            edge: .trailing,
            allowsFullSwipe: false
        ) {

            Button(role: .destructive) {

                viewModel.removeFavourite(
                    favourite.id
                )

            } label: {

                Label(
                    "Remove",
                    systemImage: "heart.slash"
                )
            }
        }
    }

    // MARK: - Statistics

    private var statisticsView: some View {

        HStack(spacing: 14) {

                Image(systemName: "heart.fill")
                    .font(.title2)
                    .foregroundStyle(.red)
                    .frame(width: 52, height: 52)
                    .background(
                        Color.white.opacity(0.10),
                        in: Circle()
                    )

                VStack(alignment: .leading, spacing: 5) {

                    Text(savedProfileTitle)
                        .font(.headline)
                        .foregroundStyle(.white)

                    Text("Keep track of interesting people.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.8))
                }

                Spacer()
            }
            .padding(14)
            .background(CrossPathTheme.radarBackground, in: RoundedRectangle(cornerRadius: CrossPathTheme.Radius.large))
    }

    private var savedProfileTitle: String {

        let count = viewModel.favouriteCount

        return count == 1
            ? "1 Saved Profile"
            : "\(count) Saved Profiles"
    }

    // MARK: - Empty State

    private var emptyStateView: some View {

        ContentUnavailableView(
            "No Favourites Yet",
            systemImage: "heart",
            description: Text(
                """
                Tap the heart on a nearby or previously \
                encountered profile to save it here.
                """
            )
        )
    }

    // MARK: - Options Menu

    private var optionsMenu: some View {

        Menu {

            Picker(
                "Sort By",
                selection: $sortOption
            ) {

                ForEach(SortOption.allCases) { option in

                    Label(
                        option.rawValue,
                        systemImage: option.icon
                    )
                    .tag(option)
                }
            }

            Divider()

            Button(role: .destructive) {

                showClearConfirmation = true

            } label: {

                Label(
                    "Clear All Favourites",
                    systemImage: "trash"
                )
            }

        } label: {

            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("Favourite options")
        .disabled(viewModel.favourites.isEmpty)
    }
}
