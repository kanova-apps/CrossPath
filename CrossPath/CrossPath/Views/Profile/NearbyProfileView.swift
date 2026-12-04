//
//  NearbyProfileView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct NearbyProfileView: View {

    @EnvironmentObject
    private var viewModel: DiscoveryViewModel

    @Environment(\.dismiss)
    private var dismiss

    let user: NearbyUser

    // MARK: - Computed Properties

    private var currentUser: NearbyUser {

        viewModel.nearbyUsers.first {

            $0.profile.id == user.profile.id

        } ?? user
    }

    private var profile: UserProfile {
        currentUser.profile
    }

    private var matchResult: MatchResult {
        viewModel.matchResult(for: currentUser)
    }
    
    private var intelligentMatch: IntelligentMatchResult? {

        viewModel.intelligentMatch(
            for: currentUser
        )
    }
    
    private var isFavourite: Bool {
        viewModel.isFavourite(profile.id)
    }

    // MARK: - Body

    var body: some View {

        List {

            profileSection

            availabilitySection

            matchSection

            goalAlignmentSection

            whyYouMatchSection

            aboutSection

            NetworkingProfileSection(
                profile: profile
            )

            interestsSection

            intentsSection
        }
        .listStyle(.insetGrouped)
        .tint(CrossPathTheme.accent)
        .navigationTitle("Nearby Profile")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {

            ToolbarItem(placement: .topBarLeading) {

                FavouriteButton(
                    isFavourite: isFavourite
                ) {

                    viewModel.toggleFavourite(currentUser)
                }
            }

            ToolbarItemGroup(placement: .topBarTrailing) {

                ProfileSafetyMenu(profile: profile, source: currentUser.discoverySource == .bluetooth ? "bluetooth" : nil)

                Button("Done") {

                    dismiss()
                }
            }
        }
        .onChange(of: viewModel.isBlocked(profile.id)) { _, isBlocked in

            if isBlocked {

                dismiss()
            }
        }
    }

    // MARK: - Profile

    private var profileSection: some View {
        Section {
            VStack(spacing: CrossPathTheme.Spacing.lg) {
                VStack(spacing: CrossPathTheme.Spacing.md) {
                    Text(profile.initials.isEmpty ? "?" : profile.initials)
                        .font(.largeTitle.bold())
                        .foregroundStyle(CrossPathTheme.radarBackground)
                        .frame(width: 88, height: 88)
                        .background(Color(red: 0.25, green: 0.90, blue: 0.83), in: Circle())
                        .accessibilityHidden(true)

                    Text(profile.name)
                        .font(.title.bold())
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)

                    if !profile.profession.isEmpty {
                        Text(profile.profession)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.8))
                            .multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(CrossPathTheme.Spacing.xl)
                .background(CrossPathTheme.radarBackground, in: RoundedRectangle(cornerRadius: CrossPathTheme.Radius.large))

                proximityView

                if viewModel.connectionsEnabled {
                    ConnectionProfileActions(profile: profile)
                }

                if isNearby, let intelligentMatch, intelligentMatch.hasGoalAlignment {
                    GoalAlignmentBadge(alignment: intelligentMatch.goalAlignment)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, CrossPathTheme.Spacing.sm)
            .listRowBackground(Color.clear)
        }
    }

    // MARK: - Proximity

    private var proximityView: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(proximityColor)
                .frame(width: 7, height: 7)

            Text(proximityTitle)
                .font(.caption.weight(.medium))
        }
        .foregroundStyle(proximityColor)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            proximityColor.opacity(0.1),
            in: Capsule()
        )
    }

    private var isNearby: Bool {

        viewModel.nearbyUsers.contains {

            $0.profile.id == user.profile.id
        }
    }

    private var proximityTitle: String {
        isNearby
            ? currentUser.proximityTitle
            : "No longer detected"
    }

    private var proximityColor: Color {
        guard isNearby else {
            return .secondary
        }

        switch currentUser.proximity {
        case .immediate:
            return CrossPathTheme.accent

        case .near:
            return .blue

        case .far:
            return .orange
        }
    }

    // MARK: - Availability

    private var availabilitySection: some View {
        Section("Availability") {
            if isNearby {
                TimelineView(
                    .periodic(from: .now, by: 1)
                ) { _ in
                    let availability =
                        profile.currentAvailability

                    VStack(alignment: .leading, spacing: 10) {
                        AvailabilityBadge(
                            availability: availability
                        )

                        if !availability.effectiveMessage.isEmpty {
                            Text(availability.effectiveMessage)
                                .font(.subheadline)
                        }

                        if let expiresAt = availability.expiresAt,
                           !availability.isExpired {

                            HStack(spacing: 5) {
                                Image(systemName: "clock")

                                Text("Expires at")

                                Text(expiresAt, style: .time)
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                    }
                    .frame(
                        maxWidth: .infinity,
                        alignment: .leading
                    )
                }
            } else {
                Label(
                    "Current availability is unknown.",
                    systemImage: "person.crop.circle.badge.questionmark"
                )
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Match

    private var matchSection: some View {

        Section("Compatibility") {
            if !isNearby {
                Label("Based on the last available profile", systemImage: "clock")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            MatchBreakdownView(
                result: intelligentMatch?
                    .hybridResult.ruleBasedResult
                    ?? matchResult,

                hybridResult: intelligentMatch?
                    .hybridResult
            )
        }
    }

    // MARK: - About

    @ViewBuilder
    private var aboutSection: some View {
        if !profile.bio.isEmpty {
            Section("About") {
                Text(profile.bio)
            }
        }
    }

    // MARK: - Interests

    @ViewBuilder
    private var interestsSection: some View {
        if !profile.interests.isEmpty {
            Section("Interests") {
                ForEach(
                    profile.interests,
                    id: \.self
                ) { interest in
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
    
    
    // MARK: - Why You Match

    @ViewBuilder
    private var whyYouMatchSection: some View {

        if let intelligentMatch,

           !intelligentMatch.explanation.explanations.isEmpty {

            Section {

                MatchExplanationView(
                    result: intelligentMatch.explanation
                )

            } header: {

                Label(
                    "Why You Match",
                    systemImage: "sparkles"
                )
            }
        }
    }
    
    // MARK: - Goal Alignment

    @ViewBuilder
    private var goalAlignmentSection: some View {

        if isNearby,

           let intelligentMatch,

           intelligentMatch.hasGoalAlignment {

            Section {

                GoalAlignmentView(
                    result: intelligentMatch.goalResult
                )

            } header: {

                Label(
                    "Networking Compatibility",
                    systemImage: "target"
                )
            }
        }
    }
    
    
}
