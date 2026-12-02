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

    @State private var selectedUser: NearbyUser?
    @State private var displayMode: DisplayMode = .radar
    
    @State private var showFilters = false
    
    @State private var selectedOpportunity: ConnectionOpportunity?

    private enum DisplayMode: String, CaseIterable {
        case radar = "Radar"
        case list = "List"
    }

    // MARK: - Body
    
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {

                NavigationLink {
                    EventModeView().environmentObject(viewModel)
                } label: {
                    Label(viewModel.activeEvent?.name ?? "Event Networking", systemImage: "calendar.badge.plus")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered)

                discoveryControlSection

                if viewModel.profileCompletion.score < 80 {

                    profileImprovementBanner
                }

                displayModeSection

                if viewModel.hasActiveFilters {

                    filterSummarySection
                }

                intelligentMatchingStatusSection

                discoveryContent

                nearbyOpportunitiesSection

                headerSection
            }
            .padding(16)
        }
        .navigationTitle("Discover")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                filterButton
            }
        }
        .sheet(item: $selectedUser) { user in
            NavigationStack {
                NearbyProfileView(user: user)
            }
            .environmentObject(viewModel)
        }
        .sheet(isPresented: $showFilters) {
            NavigationStack {
                DiscoveryFilterView(
                    filter: viewModel.filter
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
                .foregroundStyle(.teal)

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
                .foregroundStyle(.teal)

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
            .foregroundStyle(.teal)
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
                .foregroundStyle(.teal)

            VStack(alignment: .leading, spacing: 6) {

                HStack {

                    Text("Improve Your Profile")
                        .font(.subheadline.weight(.semibold))

                    Spacer()

                    Text("\(completion.score)%")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.teal)
                }

                ProgressView(value: completion.progress)
                    .tint(.teal)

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

//    // MARK: - Discovery Controls
//
//    private var discoveryControlSection: some View {
//        VStack(spacing: 12) {
//            HStack {
//                Circle()
//                    .fill(
//                        viewModel.isDiscovering
//                            ? Color.green
//                            : Color.secondary
//                    )
//                    .frame(width: 10, height: 10)
//
//                Text(
//                    viewModel.isDiscovering
//                        ? "Discovery Active"
//                        : "Discovery Inactive"
//                )
//                .font(.subheadline.weight(.semibold))
//
//                Spacer()
//
//                if viewModel.isDiscovering {
//                    Text(
//                        "\(viewModel.filteredUsers.count) nearby"
//                    )
//                    .font(.caption)
//                    .foregroundStyle(.secondary)
//                }
//            }
//
//            Button(action: toggleDiscovery) {
//                Label(
//                    viewModel.isDiscovering
//                        ? "Stop Discovery"
//                        : "Start Discovery",
//                    systemImage: viewModel.isDiscovering
//                        ? "stop.circle.fill"
//                        : "antenna.radiowaves.left.and.right"
//                )
//                .font(.headline)
//                .frame(maxWidth: .infinity)
//                .padding(.vertical, 14)
//                .foregroundStyle(.white)
//                .background(
//                    viewModel.isDiscovering
//                        ? Color.red
//                        : Color.teal
//                )
//                .clipShape(
//                    RoundedRectangle(cornerRadius: 14)
//                )
//            }
//            .buttonStyle(.plain)
//
//            Text(
//                viewModel.isDiscovering
//                    ? "Your shared profile is visible to nearby users."
//                    : "You are not currently visible to nearby users."
//            )
//            .font(.caption)
//            .foregroundStyle(.secondary)
//            .multilineTextAlignment(.center)
//        }
//        .padding()
//        .background(
//            Color(uiColor: .secondarySystemBackground)
//        )
//        .clipShape(
//            RoundedRectangle(cornerRadius: 18)
//        )
//    }
    
    // MARK: - Discovery Control

    private var discoveryControlSection: some View {

        VStack(spacing: 12) {

            discoveryStatusView

            Label(
                viewModel.bluetoothStatus,
                systemImage: "antenna.radiowaves.left.and.right"
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(
                maxWidth: .infinity,
                alignment: .leading
            )

            Group {
                if let session = viewModel.discoverySession {

                    DiscoverySessionView(session: session)

                } else {

                    DiscoveryDurationPicker(
                        selection: $viewModel.selectedDuration
                    )
                    .disabled(viewModel.isStartingDiscovery)
                }
            }
            .frame(minHeight: 110)
            .transaction { transaction in
                transaction.animation = nil
                transaction.disablesAnimations = true
            }

            discoveryActionButton

            Text(
                viewModel.isDiscovering
                    ? "Your profile is visible to nearby users."
                    : viewModel.isStartingDiscovery
                        ? "Preparing Bluetooth discovery..."
                        : "Your profile is currently hidden."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
        }
        .padding(14)
        .background(
            Color(uiColor: .secondarySystemBackground)
        )
        .clipShape(
            RoundedRectangle(cornerRadius: 18)
        )
        .transaction { transaction in
            transaction.animation = nil
            transaction.disablesAnimations = true
        }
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
                        : "Discovery Inactive"
            )
            .font(.subheadline.weight(.semibold))

            Spacer()

            if viewModel.isDiscovering {

                Text(
                    "\(viewModel.filteredUsers.count) nearby"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }
    
    private var discoveryActionButton: some View {

        let isActive =
            viewModel.isDiscovering ||
            viewModel.isStartingDiscovery

        return Button {
            var transaction = Transaction(animation: nil)
            transaction.disablesAnimations = true

            withTransaction(transaction) {
                viewModel.toggleDiscovery()
            }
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
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(
                isActive ? Color.red : Color.teal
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
            radarSection

        case .list:
            nearbyUsersSection
        }
    }

    // MARK: - Radar

    private var radarSection: some View {
        VStack(spacing: 12) {
            if viewModel.isDiscovering &&
                !viewModel.nearbyUsers.isEmpty &&
                viewModel.filteredUsers.isEmpty {

                noMatchingUsersView

            } else {

                RadarView(
                    users: viewModel.filteredUsers,
                    isDiscovering: viewModel.isDiscovering
                ) { user in
                    selectedUser = user
                }
            }
        }
        .padding(12)
        .background(
            Color(uiColor: .secondarySystemBackground)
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
                        .foregroundStyle(.teal)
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
                        Button {
                            selectedUser = user
                        } label: {
                            nearbyUserRow(user)
                        }
                        .buttonStyle(.plain)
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
            Color(uiColor: .secondarySystemBackground)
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
            .tint(.teal)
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
        .foregroundStyle(.white)
        .frame(width: 54, height: 54)
        .background(
            LinearGradient(
                colors: [.teal, .blue],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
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
                .tint(.teal)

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
        user.proximity.title
    }

    private func proximityColor(
        for user: NearbyUser
    ) -> Color {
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

    private func toggleDiscovery() {
        if viewModel.isDiscovering {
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
