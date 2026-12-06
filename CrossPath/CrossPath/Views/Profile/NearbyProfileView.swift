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

            matchSection

            aboutSection

            interestsSection

            availabilitySection

            goalAlignmentSection

            whyYouMatchSection

            NetworkingProfileSection(
                profile: profile
            )

            intentsSection
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(12)
        .contentMargins(.top, 12, for: .scrollContent)
        .tint(CrossPathTheme.accent)
        .navigationTitle("Nearby Profile")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {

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
            VStack(spacing: 12) {
                VStack(spacing: 8) {
                    Text(profile.initials.isEmpty ? "?" : profile.initials)
                        .font(.largeTitle.bold())
                        .foregroundStyle(CrossPathTheme.radarBackground)
                        .frame(width: 64, height: 64)
                        .background(Color(red: 0.25, green: 0.90, blue: 0.83), in: Circle())
                        .accessibilityHidden(true)

                    Text(profile.name)
                        .font(.title2.bold())
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)

                    if !profile.profession.isEmpty {
                        Text(profile.profession)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.8))
                            .multilineTextAlignment(.center)
                    }
                    HStack(spacing: 6) {
                        Circle().fill(isNearby ? Color(red: 0.25, green: 0.90, blue: 0.83) : Color.gray)
                            .frame(width: 7, height: 7)
                        Text(proximityTitle)
                            .font(.caption.weight(.medium))
                    }
                    .foregroundStyle(.white.opacity(0.9))
                }
                .frame(maxWidth: .infinity)
                .padding(16)
                .background(CrossPathTheme.radarBackground, in: RoundedRectangle(cornerRadius: CrossPathTheme.Radius.large))

                HStack(alignment: .center, spacing: 12) {
                    if viewModel.connectionsEnabled {
                        ConnectionProfileActions(profile: profile)
                            .controlSize(.large)
                            .frame(maxWidth: .infinity)
                    } else {
                        Spacer(minLength: 0)
                    }
                    FavouriteButton(isFavourite: isFavourite) {
                        viewModel.toggleFavourite(currentUser)
                    }
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                }

                if isNearby, let intelligentMatch, intelligentMatch.hasGoalAlignment {
                    GoalAlignmentBadge(alignment: intelligentMatch.goalAlignment)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .listRowBackground(Color.clear)
        }
    }

    // MARK: - Proximity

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
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach(profile.interests, id: \.self) { interest in
                        Text(interest)
                            .font(.subheadline.weight(.medium))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity)
                            .foregroundStyle(CrossPathTheme.accent)
                            .background(CrossPathTheme.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
                    }
                }
                .padding(.vertical, 4)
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
