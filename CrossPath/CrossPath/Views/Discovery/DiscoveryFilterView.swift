//
//  DiscoveryFilterView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI
import CoreBluetooth
import UIKit

struct DiscoveryFilterView: View {

    @Environment(\.dismiss)
    private var dismiss

    @EnvironmentObject
    private var viewModel: DiscoveryViewModel

    @State private var draft: DiscoveryFilter
    @AppStorage("discovery.locationChoiceMade") private var locationChoiceMade = false

    // MARK: - Initialization

    @EnvironmentObject private var authentication: AuthenticationViewModel
    @Binding private var gpsEnabled: Bool
    @Binding private var gpsRadius: Int
    @Binding private var resultSource: String
    @Binding private var resultQuery: String
    @Binding private var minimumOverlap: Int
    @Binding private var gpsBusy: Bool

    init(filter: DiscoveryFilter, gpsEnabled: Binding<Bool> = .constant(false), gpsRadius: Binding<Int> = .constant(25), resultSource: Binding<String> = .constant("All"), resultQuery: Binding<String> = .constant(""), minimumOverlap: Binding<Int> = .constant(0), gpsBusy: Binding<Bool> = .constant(false)) {
        _draft = State(initialValue: filter)
        _gpsEnabled = gpsEnabled
        _gpsRadius = gpsRadius
        _resultSource = resultSource
        _resultQuery = resultQuery
        _minimumOverlap = minimumOverlap
        _gpsBusy = gpsBusy
    }

    private var sessionBusy: Bool { viewModel.isDiscovering || viewModel.isStartingDiscovery || viewModel.discoveryPaused }

    private var providerSection: some View {
        Section {
            Toggle(isOn: Binding(get: { viewModel.bluetoothDiscoveryEnabled }, set: { viewModel.setBluetoothDiscoveryEnabled($0) })) {
                methodLabel("Bluetooth", subtitle: "Discover nearby devices", icon: "antenna.radiowaves.left.and.right")
            }
                .disabled(sessionBusy || viewModel.bluetoothEnablePending)
            if viewModel.bluetoothEnablePending || viewModel.bluetoothState != .poweredOn {
                Text(viewModel.bluetoothStatus).font(.caption).foregroundStyle(.secondary)
            }
            #if DEBUG || CROSSPATH_BETA || CROSSPATH_PRODUCTION_NETWORKING
            Toggle(isOn: $viewModel.wifiDiscoveryEnabled) {
                methodLabel("Wi-Fi", subtitle: "Discover on your local network", icon: "wifi")
            }
                .disabled(sessionBusy)
            Toggle(isOn: Binding(get: { gpsEnabled }, set: { gpsEnabled = $0; locationChoiceMade = true })) {
                methodLabel("Location (opt-in)", subtitle: "Discover within your selected radius", icon: "location")
            }
                .disabled(sessionBusy || gpsBusy || !authentication.configured || !authentication.signedIn || authentication.recovery)
            if gpsEnabled {
                Picker("Location radius", selection: $gpsRadius) {
                    ForEach([1, 5, 10, 15, 25], id: \.self) { Text("\($0) km").tag($0) }
                }.disabled(sessionBusy || gpsBusy)
                Text("Rounded coordinates are shared during discovery. A cloud account and internet access are required. Local and cloud identities remain separate.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            #endif
        } header: { Text("Discovery methods") } footer: {
            Text(sessionBusy ? "Stop discovery to change methods. Settings here take effect immediately." : "Method settings take effect immediately, even if you cancel filters.")
        }
    }

    private var settingsHeader: some View {
        HStack(alignment: .center, spacing: 14) {
            Image(systemName: "antenna.radiowaves.left.and.right")
                .font(.title2)
                .foregroundStyle(Color(red: 0.47, green: 0.87, blue: 0.83))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Discover your way")
                    .font(.headline)
                    .foregroundStyle(.white)
                Text("Choose how you find people and refine your results.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.78))
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 0.05, green: 0.075, blue: 0.137), in: RoundedRectangle(cornerRadius: 16))
    }

    private func methodLabel(_ title: String, subtitle: String, icon: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: icon)
                .foregroundStyle(.teal)
                .accessibilityHidden(true)
        }
    }

    // MARK: - Body

    var body: some View {
        Form {
            Section {
                settingsHeader
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            providerSection
            #if DEBUG || CROSSPATH_BETA || CROSSPATH_PRODUCTION_NETWORKING
            Section("Nearby results · changes immediately") {
                Picker("Source", selection: $resultSource) {
                    ForEach(["All", "Bluetooth", "Wi-Fi", "GPS"], id: \.self) { Text($0).tag($0) }
                }
                TextField("Search profiles", text: $resultQuery)
                Stepper("Interest overlap: \(minimumOverlap)%", value: $minimumOverlap, in: 0...100, step: 10)
                Button("Reset nearby results") { resultSource = "All"; resultQuery = ""; minimumOverlap = 0 }
            }
            #endif
            intentSection

            availabilitySection

            matchScoreSection

            proximitySection

            interestsSection

            sortingSection

            resetSection
        }
        .alert("Bluetooth Discovery", isPresented: Binding(get: { viewModel.bluetoothSettingsNotice != nil }, set: { if !$0 { viewModel.clearBluetoothSettingsNotice() } })) {
            if viewModel.bluetoothState == .unauthorized {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
            }
            Button("OK", role: .cancel) { viewModel.clearBluetoothSettingsNotice() }
        } message: { Text(viewModel.bluetoothSettingsNotice ?? "") }
        .task { viewModel.preparePreferredBluetooth() }
        .navigationTitle("Discovery Settings")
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
            .pickerStyle(.menu)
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
            .pickerStyle(.menu)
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
