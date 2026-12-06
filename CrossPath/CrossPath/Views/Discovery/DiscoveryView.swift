//
//  DiscoveryView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct DiscoveryView: View {

    @EnvironmentObject
    private var viewModel: DiscoveryViewModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @EnvironmentObject private var authentication: AuthenticationViewModel

    @State private var selectedUser: NearbyUser?
    @State private var displayMode: DisplayMode = .radar
    
    @State private var showFilters = false
    @State private var showLocationConsent = false
    @AppStorage("discovery.locationChoiceMade") private var locationChoiceMade = false
    @AppStorage("discovery.gpsRadius") private var gpsRadius = 25
    @State private var resultSource = "All"
    @State private var resultQuery = ""
    @State private var minimumOverlap = 0
    @State private var gpsBusy = false
    
    @State private var selectedOpportunity: ConnectionOpportunity?

    private enum DisplayMode: String, CaseIterable {
        case radar = "Radar"
        case list = "List"
    }

    // MARK: - Body
    
    var body: some View {
        ScrollView {
            VStack(spacing: 12) {

                NavigationLink {
                    EventModeView().environmentObject(viewModel)
                } label: {
                    Label(viewModel.activeEvent?.name ?? "Event Networking", systemImage: "calendar.badge.plus")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered)

                discoveryControlSection

                displayModeSection

                #if DEBUG || CROSSPATH_BETA || CROSSPATH_PRODUCTION_NETWORKING
                UnifiedDiscoveryPanel(showResults: displayMode == .list, showRadar: displayMode == .radar, enabled: $viewModel.gpsDiscoveryEnabled, radius: $gpsRadius, query: $resultQuery, source: $resultSource, minimum: $minimumOverlap, busy: $gpsBusy)
                    .padding(12)
                    .frame(maxWidth: .infinity)
                    .background(CrossPathTheme.surface, in: RoundedRectangle(cornerRadius: 18))
                #endif

                if viewModel.profileCompletion.score < 80 {

                    profileImprovementBanner
                }

                if viewModel.hasActiveFilters {

                    filterSummarySection
                }

                intelligentMatchingStatusSection

                discoveryContent

                nearbyOpportunitiesSection

            }
            .padding(16)
        }
        .background(CrossPathTheme.background)
        .navigationTitle("Discover")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                filterButton
            }
        }
        .sensoryFeedback(.selection, trigger: selectedUser?.profile.id) { _, new in new != nil }
        .sensoryFeedback(.selection, trigger: viewModel.isDiscovering)
        .sheet(item: $selectedUser) { user in
            NavigationStack {
                NearbyProfileView(user: user)
            }
            .environmentObject(viewModel)
        }
        .alert("Include location discovery?", isPresented: $showLocationConsent) {
            Button("Enable Location") {
                locationChoiceMade = true
                viewModel.gpsDiscoveryEnabled = true
                viewModel.startDiscovery()
            }
            Button("Local Discovery Only", role: .cancel) {
                locationChoiceMade = true
                viewModel.startDiscovery()
            }
        } message: {
            Text("Share rounded coordinates during active discovery to find people within your selected radius (25 km by default). You can change this in Discovery Settings.")
        }
        .alert("Bluetooth Discovery", isPresented: Binding(get: { !showFilters && viewModel.bluetoothSettingsNotice != nil }, set: { if !$0 { viewModel.clearBluetoothSettingsNotice() } })) {
            Button("OK", role: .cancel) { viewModel.clearBluetoothSettingsNotice() }
        } message: { Text(viewModel.bluetoothSettingsNotice ?? "") }
        .sheet(isPresented: $showFilters) {
            NavigationStack {
                DiscoveryFilterView(
                    filter: viewModel.filter, gpsEnabled: $viewModel.gpsDiscoveryEnabled, gpsRadius: $gpsRadius, resultSource: $resultSource, resultQuery: $resultQuery, minimumOverlap: $minimumOverlap, gpsBusy: $gpsBusy
                )
            }
            .environmentObject(viewModel)
        }
        .sheet(item: $selectedOpportunity) { opportunity in

            NavigationStack {

                OpportunityDetailView(
                    opportunity: opportunity
                )
                .environmentObject(viewModel)
            }
        }
        .task(id: viewModel.isDiscovering) {

            guard viewModel.isDiscovering else {
                return
            }

            while !Task.isCancelled {

                do {
                    try await Task.sleep(for: .seconds(1))
                } catch {
                    return
                }

                guard !Task.isCancelled else {
                    return
                }

                viewModel.validateEvent()
                viewModel.refreshAvailabilityFilters()
            }
        }
    }
    
    // MARK: - Opportunities

    private var visibleOpportunities: [ConnectionOpportunity] {

        let visibleProfileIDs = Set(
            viewModel.filteredUsers.map(\.profile.id)
        )

        return viewModel.nearbyOpportunities.filter {

            visibleProfileIDs.contains($0.profile.id)
        }
    }
    
    @ViewBuilder
    private var nearbyOpportunitiesSection: some View {

        if viewModel.isDiscovering,
           !visibleOpportunities.isEmpty {

            NearbyOpportunitiesView(
                opportunities: visibleOpportunities,
                onSelect: selectOpportunity
            )
        }
    }
    
    // MARK: - Actions
    
    private func selectOpportunity(
        _ opportunity: ConnectionOpportunity
    ) {

        guard viewModel.isDiscovering,

              let user = viewModel.filteredUsers.first(
                  where: {
                      $0.profile.id == opportunity.profile.id
                  }
              ),

              let currentOpportunity =
                  viewModel.opportunities(for: user).first(
                      where: {
                          $0.id == opportunity.id
                      }
                  ) else {

            return
        }

        selectedOpportunity = currentOpportunity
    }
    
    // MARK: - Filter Button

    private var filterButton: some View {
        Button {
            showFilters = true
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(
                    systemName:
                        "line.3.horizontal.decrease.circle"
                )
                .font(.system(size: 23))
                .foregroundStyle(CrossPathTheme.accent)

                if viewModel.hasActiveFilters {
                    Text("\(viewModel.activeFilterCount)")
                        .font(.system(
                            size: 9,
                            weight: .bold
                        ))
                        .foregroundStyle(.white)
                        .frame(width: 16, height: 16)
                        .background(Color.teal)
                        .clipShape(Circle())
                        .offset(x: 7, y: -5)
                }
            }
        }
        .accessibilityLabel("Discovery filters")
        .accessibilityValue(
            "\(viewModel.activeFilterCount) active filters"
        )
    }
    
    // MARK: - Filter Summary

    private var filterSummarySection: some View {
        HStack(spacing: 8) {
            Image(systemName: "line.3.horizontal.decrease")
                .foregroundStyle(CrossPathTheme.accent)

            VStack(alignment: .leading, spacing: 3) {
                Text(
                    "\(viewModel.activeFilterCount) active filters"
                )
                .font(.caption.weight(.semibold))

                if viewModel.isDiscovering {
                    Text(
                        "\(viewModel.filteredUsers.count) of " +
                        "\(viewModel.totalNearbyCount) people"
                    )
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Button("Clear") {
                viewModel.resetFilters()
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(CrossPathTheme.accent)
            .buttonStyle(.plain)
        }
        .padding(12)
        .background(
            Color.teal.opacity(0.08),
            in: RoundedRectangle(cornerRadius: 12)
        )
    }
    
    // MARK: - Profile Improvement

    private var profileImprovementBanner: some View {

        let completion = viewModel.profileCompletion

        return HStack(spacing: 12) {

            Image(systemName: "person.crop.circle.badge.plus")
                .font(.title2)
                .foregroundStyle(CrossPathTheme.accent)

            VStack(alignment: .leading, spacing: 6) {

                HStack {

                    Text("Improve Your Profile")
                        .font(.subheadline.weight(.semibold))

                    Spacer()

                    Text("\(completion.score)%")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CrossPathTheme.accent)
                }

                ProgressView(value: completion.progress)
                    .tint(CrossPathTheme.accent)

                if let suggestion = completion.nextSuggestion {

                    Text(suggestion.suggestion)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text("Visit My Profile to add more details.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(
            Color.teal.opacity(0.08),
            in: RoundedRectangle(cornerRadius: 14)
        )
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Discover people around you")
                .font(.title2.bold())

            Text(
                "Find nearby people who share your interests and goals."
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Discovery Control

    private var discoveryControlSection: some View {

        VStack(spacing: 12) {

            discoveryStatusView

            Group {
                if let session = viewModel.discoverySession {

                    DiscoverySessionView(session: session)
                        .transition(.opacity)

                } else {

                    DiscoveryDurationPicker(
                        selection: $viewModel.selectedDuration
                    )
                    .disabled(viewModel.isStartingDiscovery)
                    .transition(.opacity)
                }
            }
            .frame(minHeight: 0)

            HStack(spacing: 8) {
                discoveryActionButton
                Button { showFilters = true } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.headline)
                        .foregroundStyle(Color(red: 0.47, green: 0.87, blue: 0.83))
                        .frame(width: 48, height: 48)
                        .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Discovery settings")
            }
            if !viewModel.isDiscovering {
                Text(viewModel.isStartingDiscovery ? "Preparing discovery…" : viewModel.discoveryPaused ? "Discovery paused." : "Your profile is currently hidden.")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.75))
                    .multilineTextAlignment(.center)
                    .transition(.opacity)
            }
        }
        .padding(12)
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .background(Color(red: 0.05, green: 0.075, blue: 0.14))
        .clipShape(
            RoundedRectangle(cornerRadius: 18)
        )
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.28), value: viewModel.isDiscovering)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.28), value: viewModel.isStartingDiscovery)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.28), value: viewModel.discoveryPaused)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.28), value: viewModel.discoverySession != nil)
    }
    
    private var discoveryStatusView: some View {

        HStack(spacing: 8) {

            Circle()
                .fill(
                    viewModel.isDiscovering
                        ? Color.green
                        : viewModel.isStartingDiscovery
                            ? Color.orange
                            : Color.secondary
                )
                .frame(width: 8, height: 8)

            Text(
                viewModel.isDiscovering
                    ? "Discovery Active"
                    : viewModel.isStartingDiscovery
                        ? "Starting Discovery"
                        : viewModel.discoveryPaused ? "Discovery Paused" : "Discovery Inactive"
            )
            .font(.subheadline.weight(.semibold))

            Spacer()

            if viewModel.isDiscovering {

                Text(
                    "\(viewModel.filteredUsers.count) local"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }
    
    private var discoveryActionButton: some View {

        let isActive =
            viewModel.isDiscovering ||
            viewModel.isStartingDiscovery || viewModel.discoveryPaused

        return Button {
            requestDiscovery()
        } label: {

            HStack(spacing: 8) {

                if viewModel.isStartingDiscovery {

                    ProgressView()
                        .tint(.white)

                    Text("Cancel Discovery")

                } else {

                    Image(
                        systemName: isActive
                            ? "stop.circle.fill"
                            : "antenna.radiowaves.left.and.right"
                    )

                    Text(
                        isActive
                            ? "Stop Discovery"
                            : "Start Discovery"
                    )
                }
            }
            .font(.headline)
            .contentTransition(.opacity)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .frame(minHeight: 48)
            .background(
                isActive ? Color(red: 0.70, green: 0.12, blue: 0.18) : Color(red: 0, green: 0.38, blue: 0.35)
            )
            .clipShape(
                RoundedRectangle(cornerRadius: 14)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Display Mode

    private var displayModeSection: some View {
        Picker("Display Mode", selection: $displayMode) {
            ForEach(DisplayMode.allCases, id: \.self) { mode in
                Label(
                    mode.rawValue,
                    systemImage: mode == .radar
                        ? "scope"
                        : "list.bullet"
                )
                .tag(mode)
            }
        }
        .pickerStyle(.segmented)
    }

    // MARK: - Discovery Content

    @ViewBuilder
    private var discoveryContent: some View {
        switch displayMode {
        case .radar:
            #if DEBUG || CROSSPATH_BETA || CROSSPATH_PRODUCTION_NETWORKING
            EmptyView() // Unified panel owns the combined radar.
            #else
            radarSection
            #endif

        case .list:
            #if DEBUG || CROSSPATH_BETA || CROSSPATH_PRODUCTION_NETWORKING
            EmptyView() // Unified panel owns the combined list.
            #else
            nearbyUsersSection
            #endif
        }
    }

    // MARK: - Radar

    private var radarSection: some View {
        VStack(spacing: 12) {
            #if DEBUG || CROSSPATH_BETA || CROSSPATH_PRODUCTION_NETWORKING
            Text("Bluetooth radar · use List for all sources")
                .font(.caption).foregroundStyle(.secondary)
            #endif
            if viewModel.isDiscovering &&
                !viewModel.nearbyUsers.isEmpty &&
                viewModel.filteredUsers.isEmpty {

                noMatchingUsersView

            } else {

                RadarView(
                    users: viewModel.filteredUsers.filter { $0.discoverySource == .bluetooth },
                    isDiscovering: viewModel.isDiscovering
                ) { user in
                    selectedUser = user
                }
                if viewModel.isDiscovering && !viewModel.filteredUsers.isEmpty {
                    Button("View all nearby people") { displayMode = .list }
                        .buttonStyle(.bordered)
                }
            }
        }
        .padding(12)
        .background(
            CrossPathTheme.surface
        )
        .clipShape(
            RoundedRectangle(cornerRadius: 20)
        )
    }

    // MARK: - Nearby Users

    private var nearbyUsersSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Nearby People")
                    .font(.headline)

                Spacer()

                if viewModel.isDiscovering {
                    Text("\(viewModel.filteredUsers.count)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(CrossPathTheme.accent)
                }
            }

            if !viewModel.isDiscovering {

                inactiveView

            } else if viewModel.nearbyUsers.isEmpty {

                emptyStateView

            } else if viewModel.filteredUsers.isEmpty {

                noMatchingUsersView

            } else {

                LazyVStack(spacing: 12) {
                    ForEach(viewModel.filteredUsers, id: \.profile.id) { user in
                        HStack(spacing: 8) {
                            Button {
                                selectedUser = user
                            } label: {
                                nearbyUserRow(user)
                            }
                            .buttonStyle(.plain)
                            if NetworkingBuildConfiguration.encryptedConnectionsEnabled,
                               !viewModel.isBlocked(user.profile.id),
                               viewModel.connectionRelationship(for: user.profile.id) == .connected,
                               let connection = viewModel.connectionSnapshot.connected.first(where: {
                                   $0.remoteProfileID == user.profile.id && $0.localProfileID == viewModel.profile.id
                               }) {
                                NavigationLink {
                                    BluetoothChatView(connection: connection)
                                } label: {
                                    Image(systemName: "message.fill")
                                        .frame(minWidth: 44, minHeight: 44)
                                }
                                .buttonStyle(.bordered)
                                .accessibilityLabel("Message \(user.profile.name)")
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Nearby User Row

    // MARK: - Nearby User Row

    private func nearbyUserRow(
        _ user: NearbyUser
    ) -> some View {

        HStack(spacing: 12) {

            avatarView(user)

            VStack(alignment: .leading, spacing: 5) {

                HStack(spacing: 6) {

                    Text(user.profile.name)
                        .font(.headline)
                        .foregroundStyle(.primary)

                    AvailabilityBadge(
                        availability: user.profile.currentAvailability
                    )
                }

                if !user.profile.profession.isEmpty {

                    Text(user.profile.profession)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 5) {

                    Circle()
                        .fill(proximityColor(for: user))
                        .frame(width: 7, height: 7)

                    Text(proximityTitle(for: user))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                // MARK: - Goal Alignment

                if let intelligentMatch =
                    viewModel.intelligentMatch(for: user),

                   intelligentMatch.hasGoalAlignment {

                    GoalAlignmentBadge(
                        alignment: intelligentMatch.goalAlignment
                    )
                }

                if !user.profile.interests.isEmpty {

                    Text(
                        user.profile.interests
                            .prefix(3)
                            .joined(separator: " · ")
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            matchScoreView(user)

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(14)
        .background(
            CrossPathTheme.surface
        )
        .clipShape(
            RoundedRectangle(cornerRadius: 16)
        )
        .contentShape(Rectangle())
    }
    
    private var noMatchingUsersView: some View {
        ContentUnavailableView {
            Label(
                "No Matching People",
                systemImage: "line.3.horizontal.decrease.circle"
            )
        } description: {
            Text(
                "Nearby people were found, but none match your current filters."
            )
        } actions: {
            Button("Clear Filters") {
                viewModel.resetFilters()
            }
            .buttonStyle(.borderedProminent)
            .tint(CrossPathTheme.accent)
        }
    }

    // MARK: - Avatar

    private func avatarView(
        _ user: NearbyUser
    ) -> some View {
        Text(
            user.profile.initials.isEmpty
                ? "?"
                : user.profile.initials
        )
        .font(.headline)
        .foregroundStyle(Color(red: 0.47, green: 0.87, blue: 0.83))
        .frame(width: 46, height: 46)
        .background(Color(red: 0.05, green: 0.075, blue: 0.14))
        .clipShape(Circle())
    }

    // MARK: - Match Score

    private func matchScoreView(
        _ user: NearbyUser
    ) -> some View {
        VStack(spacing: 4) {
            Text("\(user.matchScore)%")
                .font(.headline.bold())
                .foregroundStyle(
                    matchColor(for: user.matchScore)
                )

            Text("Match")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(minWidth: 52)
    }

    private func matchColor(
        for score: Int
    ) -> Color {
        switch score {
        case 80...100:
            return .green

        case 60..<80:
            return .teal

        case 40..<60:
            return .orange

        default:
            return .secondary
        }
    }

    // MARK: - Empty State

    private var emptyStateView: some View {
        VStack(spacing: 14) {
            ProgressView()
                .controlSize(.large)
                .tint(CrossPathTheme.accent)

            Text("Searching nearby...")
                .font(.headline)

            Text(
                "Other CrossPath users will appear here when they are nearby and discovery is active."
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(30)
    }

    // MARK: - Inactive State

    private var inactiveView: some View {
        ContentUnavailableView(
            "Discovery is inactive",
            systemImage: "antenna.radiowaves.left.and.right.slash",
            description: Text(
                "Start discovery to find people around you."
            )
        )
    }

    // MARK: - Proximity

    private func proximityTitle(
        for user: NearbyUser
    ) -> String {
        user.proximityTitle
    }

    private func proximityColor(
        for user: NearbyUser
    ) -> Color {
        if user.discoverySource == .localNetwork { return .secondary }
        switch user.proximity {
        case .immediate:
            return .teal

        case .near:
            return .blue

        case .far:
            return .orange
        }
    }

    // MARK: - Actions

    private func requestDiscovery() {
        #if DEBUG || CROSSPATH_BETA || CROSSPATH_PRODUCTION_NETWORKING
        if !viewModel.isDiscovering && !viewModel.isStartingDiscovery && !viewModel.discoveryPaused && !locationChoiceMade && !viewModel.gpsDiscoveryEnabled && authentication.configured && authentication.signedIn && !authentication.recovery {
            showLocationConsent = true
            return
        }
        #endif
        viewModel.toggleDiscovery()
    }

    private func toggleDiscovery() {
        if viewModel.isDiscovering || viewModel.isStartingDiscovery || viewModel.discoveryPaused {
            viewModel.stopDiscovery()
        } else {
            viewModel.startDiscovery()
        }
    }
    
    
    // MARK: - Intelligent Matching Status

    @ViewBuilder
    private var intelligentMatchingStatusSection: some View {

        if viewModel.isDiscovering,
           viewModel.isIntelligentMatching,
           !viewModel.nearbyUsers.isEmpty {

            IntelligentMatchingStatusView()
        }
    }
}
