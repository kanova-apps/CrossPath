//
//  UserDetailView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct UserDetailView: View {

    @EnvironmentObject private var viewModel: DiscoveryViewModel

    let user: NearbyUser

    private var currentUser: NearbyUser {

        viewModel.nearbyUsers.first {
            $0.id == user.id
        } ?? user
    }

    var body: some View {

        ScrollView {

            VStack(spacing: 24) {

                header

                matchCard

                if !currentUser.profile.bio.isEmpty {
                    aboutSection
                }

                intentSection

                interestsSection

                commonInterestsSection
            }
            .padding()
        }
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {

        VStack(spacing: 10) {

            Text(currentUser.profile.initials)
                .font(.system(size: 44, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 120, height: 120)
                .background(
                    LinearGradient(
                        colors: [.teal, .blue],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .clipShape(Circle())

            Text(currentUser.profile.name)
                .font(.largeTitle.bold())

            Text(currentUser.profile.profession)
                .font(.title3)
                .foregroundStyle(.secondary)

            Label(
                currentUser.proximity.title,
                systemImage: "location.circle.fill"
            )
            .font(.subheadline)
            .foregroundStyle(.teal)
        }
    }

    private var matchCard: some View {

        VStack(spacing: 12) {

            Text("\(currentUser.matchScore)%")
                .font(.system(size: 44, weight: .bold))
                .foregroundStyle(.teal)

            Text("Profile Compatibility")
                .font(.headline)

            ProgressView(
                value: Double(currentUser.matchScore),
                total: 100
            )
            .tint(.teal)

            Text(
                "Based on shared interests, profession and connection preferences."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(Color.teal.opacity(0.08))
        .clipShape(
            RoundedRectangle(cornerRadius: 20)
        )
    }

    private var aboutSection: some View {

        VStack(alignment: .leading, spacing: 10) {

            Text("About")
                .font(.title2.bold())

            Text(currentUser.profile.bio)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var intentSection: some View {

        VStack(alignment: .leading, spacing: 12) {

            Text("Looking For")
                .font(.title2.bold())

            ForEach(currentUser.profile.intents) { intent in

                Label(
                    intent.title,
                    systemImage: intent.icon
                )
                .padding(12)
                .frame(
                    maxWidth: .infinity,
                    alignment: .leading
                )
                .background(Color.secondary.opacity(0.07))
                .clipShape(
                    RoundedRectangle(cornerRadius: 12)
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var interestsSection: some View {

        VStack(alignment: .leading, spacing: 12) {

            Text("Interests")
                .font(.title2.bold())

            LazyVGrid(
                columns: [
                    GridItem(.adaptive(minimum: 100))
                ],
                alignment: .leading,
                spacing: 10
            ) {

                ForEach(
                    currentUser.profile.interests,
                    id: \.self
                ) { interest in

                    Text(interest)
                        .font(.subheadline)
                        .padding(10)
                        .frame(maxWidth: .infinity)
                        .background(Color.blue.opacity(0.1))
                        .clipShape(Capsule())
                }
            }
        }
    }

    @ViewBuilder
    private var commonInterestsSection: some View {

        let interests = viewModel.commonInterests(
            with: currentUser
        )

        if !interests.isEmpty {

            VStack(alignment: .leading, spacing: 12) {

                Text("Common Interests")
                    .font(.title2.bold())

                ForEach(interests, id: \.self) { interest in

                    Label(
                        interest.capitalized,
                        systemImage: "checkmark.circle.fill"
                    )
                    .foregroundStyle(.teal)
                }
            }
            .frame(
                maxWidth: .infinity,
                alignment: .leading
            )
        }
    }
}
