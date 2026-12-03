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

        HStack(spacing: CrossPathTheme.Spacing.md) {

            avatarView

            profileInformation

            Spacer(minLength: 8)

            matchScoreView
        }
        .padding(.vertical, CrossPathTheme.Spacing.md)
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
        .foregroundStyle(Color(red: 0.25, green: 0.90, blue: 0.83))
        .frame(width: 52, height: 52)
        .background(

            CrossPathTheme.radarBackground,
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
        .padding(CrossPathTheme.Spacing.sm)
        .background(matchColor.opacity(0.09), in: RoundedRectangle(cornerRadius: CrossPathTheme.Radius.small))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(favourite.matchScore) percent match"
        )
    }
}
