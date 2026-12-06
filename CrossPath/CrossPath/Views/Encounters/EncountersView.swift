//
//  EncountersView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct EncountersView: View {

    @EnvironmentObject
    private var viewModel: DiscoveryViewModel

    @State private var searchText = ""

    @State private var showClearConfirmation = false

    // MARK: - Body

    var body: some View {

        Group {

            if viewModel.encounters.isEmpty {

                emptyStateView

            } else {

                encountersList
            }
        }
        .navigationTitle("Crossed Paths")
        .navigationBarTitleDisplayMode(.large)
        .searchable(
            text: $searchText,
            prompt: "Search crossed paths"
        )
        .toolbar {

            ToolbarItem(placement: .topBarTrailing) {

                optionsMenu
            }
        }
        .confirmationDialog(
            "Clear Encounter History?",
            isPresented: $showClearConfirmation,
            titleVisibility: .visible
        ) {

            Button(
                "Clear All History",
                role: .destructive
            ) {
                viewModel.clearEncounters()
            }

            Button("Cancel", role: .cancel) {}

        } message: {

            Text(
                "This permanently removes your locally stored encounter history."
            )
        }
        .onAppear {
            viewModel.refreshEncounters()
        }
    }

    // MARK: - Filtered Encounters

    private var filteredEncounters: [Encounter] {

        let query = searchText.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !query.isEmpty else {
            return viewModel.encounters
        }

        return viewModel.encounters.filter { encounter in

            let profile = encounter.profile

            return profile.name
                .localizedCaseInsensitiveContains(query)

            || profile.profession
                .localizedCaseInsensitiveContains(query)

            || profile.interests.contains {
                $0.localizedCaseInsensitiveContains(query)
            }
        }
    }

    private var todayEncounters: [Encounter] {
        filteredEncounters.filter(\.isToday)
    }

    private var yesterdayEncounters: [Encounter] {
        filteredEncounters.filter(\.isYesterday)
    }

    private var earlierEncounters: [Encounter] {
        filteredEncounters.filter {
            !$0.isToday && !$0.isYesterday
        }
    }

    // MARK: - List

    private var encountersList: some View {

        List {

            if searchText.isEmpty {

                Section {

                    statisticsView
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                }
            }

            if filteredEncounters.isEmpty {

                ContentUnavailableView.search(
                    text: searchText
                )

            } else {

                encounterSection(
                    title: "Today",
                    encounters: todayEncounters
                )

                encounterSection(
                    title: "Yesterday",
                    encounters: yesterdayEncounters
                )

                encounterSection(
                    title: "Earlier",
                    encounters: earlierEncounters
                )
            }
        }
        .listStyle(.insetGrouped)
        .tint(CrossPathTheme.accent)
        .transaction { transaction in
            transaction.animation = nil
            transaction.disablesAnimations = true
        }
    }

    // MARK: - Encounter Section

    @ViewBuilder
    private func encounterSection(
        title: String,
        encounters: [Encounter]
    ) -> some View {

        if !encounters.isEmpty {

            Section(title) {

                ForEach(encounters) { encounter in

                    NavigationLink {

                        EncounterDetailView(
                            encounter: encounter
                        )

                    } label: {

                        EncounterRow(
                            encounter: encounter
                        )
                    }
                    .swipeActions(
                        edge: .trailing,
                        allowsFullSwipe: false
                    ) {

                        Button(role: .destructive) {

                            viewModel.removeEncounter(
                                encounter
                            )

                        } label: {

                            Label(
                                "Delete",
                                systemImage: "trash"
                            )
                        }
                    }
                }
            }
        }
    }

    // MARK: - Statistics

    private var statisticsView: some View {

        HStack(spacing: 0) {

                statisticItem(
                    value: viewModel.totalEncounteredPeople,
                    title: "People met",
                    icon: "person.2.fill",
                    color: brandTeal
                )

                Divider().overlay(Color.white.opacity(0.15))

                statisticItem(
                    value: viewModel.todayEncounterCount,
                    title: "Today",
                    icon: "calendar",
                    color: brandTeal
                )

                Divider().overlay(Color.white.opacity(0.15))

                statisticItem(
                    value: viewModel.strongEncounterCount,
                    title: "Strong matches",
                    icon: "sparkles",
                    color: brandTeal
                )
            }
            .padding(.vertical, 16)
            .padding(.horizontal, 8)
            .background(CrossPathTheme.radarBackground, in: RoundedRectangle(cornerRadius: CrossPathTheme.Radius.large))
    }

    private var brandTeal: Color { Color(red: 0.25, green: 0.90, blue: 0.83) }

    private func statisticItem(
        value: Int,
        title: String,
        icon: String,
        color: Color
    ) -> some View {

        VStack(spacing: 5) {

            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(color)

            Text("\(value)")
                .font(.title2.bold())
                .monospacedDigit()
                .foregroundStyle(.white)

            Text(title)
                .font(.caption2)
                .foregroundStyle(Color.white.opacity(0.8))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Empty State

    private var emptyStateView: some View {

        ContentUnavailableView(
            "No Crossed Paths Yet",
            systemImage: "person.2.wave.2",
            description: Text(
                """
                People you discover nearby will appear here \
                so you can revisit their profiles later.
                """
            )
        )
    }

    // MARK: - Options

    private var optionsMenu: some View {

        Menu {

            Button(role: .destructive) {

                showClearConfirmation = true

            } label: {

                Label(
                    "Clear History",
                    systemImage: "trash"
                )
            }

        } label: {

            Image(systemName: "ellipsis.circle")
        }
        .disabled(viewModel.encounters.isEmpty)
    }
}
