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
        .foregroundStyle(Color(red: 0.25, green: 0.90, blue: 0.83))
        .frame(width: 44, height: 44)
        .background(

            CrossPathTheme.radarBackground,
            in: Circle()
        )
        .accessibilityHidden(true)
    }

    // MARK: - Profile Information

    private var profileInformation: some View {

        VStack(alignment: .leading, spacing: 3) {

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

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) {
                    ForEach(Array(profile.interests.prefix(3).enumerated()), id: \.offset) { item in
                        interestTag(item.element)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(profile.interests.prefix(3).enumerated()), id: \.offset) { item in
                        interestTag(item.element)
                    }
                }
            }
        }
    }

    private func interestTag(_ interest: String) -> some View {
        Text(interest)
            .font(.caption2)
            .lineLimit(2)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .foregroundStyle(CrossPathTheme.accent)
            .background(CrossPathTheme.accent.opacity(0.10), in: Capsule())
    }

    // MARK: - Match Score

    private var matchScoreView: some View {

        VStack(spacing: 2) {
            ZStack {
                Circle().stroke(matchColor.opacity(0.15), lineWidth: 4)
                Circle()
                    .trim(from: 0, to: CGFloat(min(100, max(0, favourite.matchScore))) / 100)
                    .stroke(matchColor, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(favourite.matchScore)%")
                    .font(.caption.bold())
                    .foregroundStyle(matchColor)
                    .monospacedDigit()
            }
            .frame(width: 48, height: 48)
            Text("Match")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(favourite.matchScore) percent match"
        )
    }
}
