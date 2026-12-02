//
//  DiscoveryFilterView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct DiscoveryFilterView: View {

    @Environment(\.dismiss)
    private var dismiss

    @EnvironmentObject
    private var viewModel: DiscoveryViewModel

    @State private var draft: DiscoveryFilter

    // MARK: - Initialization

    init(filter: DiscoveryFilter) {
        _draft = State(initialValue: filter)
    }

    // MARK: - Body

    var body: some View {
        Form {
            intentSection

            availabilitySection

            matchScoreSection

            proximitySection

            interestsSection

            sortingSection

            resetSection
        }
        .navigationTitle("Discovery Filters")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("Apply", action: applyFilters)
                    .fontWeight(.semibold)
            }
        }
    }

    // MARK: - Connection Intent

    private var intentSection: some View {
        Section("Connection Intent") {
            Picker(
                "Looking For",
                selection: $draft.intent
            ) {
                Text("All")
                    .tag(nil as ConnectionIntent?)

                ForEach(ConnectionIntent.allCases) { intent in
                    Label(
                        intent.title,
                        systemImage: intent.icon
                    )
                    .tag(Optional(intent))
                }
            }
        }
    }

    // MARK: - Availability

    private var availabilitySection: some View {
        Section("Availability") {
            Picker(
                "Status",
                selection: $draft.availability
            ) {
                Text("Any availability")
                    .tag(nil as AvailabilityStatus?)

                ForEach(AvailabilityStatus.allCases) { status in
                    Label(
                        status.title,
                        systemImage: status.icon
                    )
                    .tag(Optional(status))
                }
            }
        }
    }

    // MARK: - Minimum Match Score

    private var matchScoreSection: some View {
        Section {
            VStack(spacing: 14) {
                HStack {
                    Text("Minimum Match")

                    Spacer()

                    Text(
                        draft.minimumMatchScore == 0
                            ? "Any"
                            : "\(draft.minimumMatchScore)%"
                    )
                    .font(.headline)
                    .foregroundStyle(.teal)
                }

                Slider(
                    value: Binding(
                        get: {
                            Double(draft.minimumMatchScore)
                        },
                        set: {
                            draft.minimumMatchScore = Int($0)
                        }
                    ),
                    in: 0...100,
                    step: 5
                )
                .tint(.teal)
                .accessibilityLabel("Minimum match score")

                HStack {
                    Text("Any")

                    Spacer()

                    Text("50%")

                    Spacer()

                    Text("100%")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            .padding(.vertical, 6)

        } header: {
            Text("Compatibility")

        } footer: {
            Text(
                "Only show people who meet your minimum compatibility score."
            )
        }
    }

    // MARK: - Proximity

    private var proximitySection: some View {
        Section("Proximity") {
            Picker(
                "Distance",
                selection: $draft.proximity
            ) {
                Text("Any proximity")
                    .tag(nil as NearbyUser.Proximity?)

                ForEach(
                    NearbyUser.Proximity.allCases,
                    id: \.self
                ) { proximity in
                    Text(proximity.title)
                        .tag(Optional(proximity))
                }
            }
            .pickerStyle(.inline)
        }
    }

    // MARK: - Shared Interests

    private var interestsSection: some View {
        Section {
            Toggle(
                isOn: $draft.sharedInterestsOnly
            ) {
                Label(
                    "Shared Interests Only",
                    systemImage: "star.fill"
                )
            }
            .tint(.teal)

        } footer: {
            Text(
                "Show people with at least one interest in common."
            )
        }
    }

    // MARK: - Sorting

    private var sortingSection: some View {
        Section("Sort By") {
            Picker(
                "Sort By",
                selection: $draft.sortOption
            ) {
                ForEach(DiscoverySortOption.allCases) { option in
                    Label(
                        option.title,
                        systemImage: option.icon
                    )
                    .tag(option)
                }
            }
            .pickerStyle(.inline)
        }
    }

    // MARK: - Reset

    private var resetSection: some View {
        Section {
            Button(role: .destructive) {
                draft.reset()
            } label: {
                Label(
                    "Reset All Filters",
                    systemImage: "arrow.counterclockwise"
                )
                .frame(maxWidth: .infinity)
            }
            .disabled(!draft.isModified)
        }
    }

    // MARK: - Actions

    private func applyFilters() {
        viewModel.applyFilter(draft)

        dismiss()
    }
}
