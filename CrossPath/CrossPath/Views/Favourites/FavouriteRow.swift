//
//  FavouriteRow.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct FavouriteRow: View {

    let favourite: FavouriteProfile

    // MARK: - Computed Properties

    private var profile: UserProfile {

        favourite.profile
    }

    private var matchColor: Color {

        favourite.matchLevel.color
    }

    // MARK: - Body

    var body: some View {

        HStack(spacing: 12) {

            avatarView

            profileInformation

            Spacer(minLength: 8)

            matchScoreView
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }

    // MARK: - Avatar

    private var avatarView: some View {

        Text(
            profile.initials.isEmpty
                ? "?"
                : profile.initials
        )
        .font(.headline)
        .foregroundStyle(.white)
        .frame(width: 52, height: 52)
        .background(

            LinearGradient(
                colors: [.teal, .blue],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: Circle()
        )
        .accessibilityHidden(true)
    }

    // MARK: - Profile Information

    private var profileInformation: some View {

        VStack(alignment: .leading, spacing: 5) {

            nameView

            if !profile.profession.isEmpty {

                Text(profile.profession)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            savedDateView

            interestsView
        }
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
    }

    // MARK: - Name

    private var nameView: some View {

        HStack(spacing: 5) {

            Text(profile.name)
                .font(.headline)
                .foregroundStyle(.primary)
                .lineLimit(1)

            Image(systemName: "heart.fill")
                .font(.caption2)
                .foregroundStyle(.red)
                .accessibilityLabel("Favourite")
        }
    }

    // MARK: - Saved Date

    private var savedDateView: some View {

        HStack(spacing: 4) {

            Image(systemName: "bookmark")
                .font(.caption2)

            Text("Saved")

            Text(
                favourite.savedAt,
                format: .dateTime
                    .month(.abbreviated)
                    .day()
                    .year()
            )
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }

    // MARK: - Interests

    @ViewBuilder
    private var interestsView: some View {

        if !profile.interests.isEmpty {

            Text(
                profile.interests
                    .prefix(3)
                    .joined(separator: " · ")
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
    }

    // MARK: - Match Score

    private var matchScoreView: some View {

        VStack(spacing: 4) {

            Text("\(favourite.matchScore)%")
                .font(.title3.bold())
                .foregroundStyle(matchColor)
                .monospacedDigit()
                .contentTransition(.identity)

            Text("Match")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(minWidth: 52)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(favourite.matchScore) percent match"
        )
    }
}
