//
//  BlockedUsersView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct BlockedUsersView: View {

    @EnvironmentObject
    private var viewModel: DiscoveryViewModel

    @State private var selectedProfile: BlockedProfile?

    @State private var showUnblockConfirmation = false

    // MARK: - Body

    var body: some View {

        Group {

            if viewModel.blockedProfiles.isEmpty {

                emptyStateView

            } else {

                blockedUsersList
            }
        }
        .navigationTitle("Blocked Users")
        .navigationBarTitleDisplayMode(.large)
        .confirmationDialog(
            "Unblock User?",
            isPresented: $showUnblockConfirmation,
            titleVisibility: .visible
        ) {

            Button("Unblock") {

                if let selectedProfile {

                    viewModel.unblockProfile(
                        selectedProfile.id
                    )
                }

                selectedProfile = nil
            }

            Button("Cancel", role: .cancel) {

                selectedProfile = nil
            }

        } message: {

            Text(
                """
                This user may appear in future discovery \
                sessions. Deleted encounters and favourites \
                will not be restored.
                """
            )
        }
    }

    // MARK: - List

    private var blockedUsersList: some View {

        List {

            Section {

                summaryView
            }

            Section {

                ForEach(viewModel.blockedProfiles) {

                    profile in

                    blockedUserRow(profile)
                }

            } header: {

                Text("Blocked Profiles")

            } footer: {

                Text(
                    """
                    Blocking hides these profiles on your \
                    device. It does not prevent their devices \
                    from discovering your advertised profile.
                    """
                )
            }
        }
        .listStyle(.insetGrouped)
        .transaction { transaction in

            transaction.animation = nil

            transaction.disablesAnimations = true
        }
    }

    // MARK: - Summary

    private var summaryView: some View {

        HStack(spacing: 14) {

            Image(systemName: "shield.checkered")
                .font(.title2)
                .foregroundStyle(.teal)
                .frame(width: 52, height: 52)
                .background(
                    Color.teal.opacity(0.1),
                    in: Circle()
                )

            VStack(alignment: .leading, spacing: 5) {

                Text(
                    viewModel.blockedProfileCount == 1
                        ? "1 Blocked User"
                        : "\(viewModel.blockedProfileCount) Blocked Users"
                )
                .font(.headline)

                Text("Manage your blocking preferences.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(.vertical, 8)
    }

    // MARK: - Row

    private func blockedUserRow(
        _ profile: BlockedProfile
    ) -> some View {

        HStack(spacing: 12) {

            Text(
                profile.initials.isEmpty
                    ? "?"
                    : profile.initials
            )
            .font(.headline)
            .foregroundStyle(.secondary)
            .frame(width: 44, height: 44)
            .background(
                Color.secondary.opacity(0.1),
                in: Circle()
            )

            VStack(alignment: .leading, spacing: 5) {

                Text(profile.name)
                    .font(.headline)

                Text(
                    profile.blockedAt,
                    format: .dateTime
                        .month(.abbreviated)
                        .day()
                        .year()
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            Button("Unblock") {

                selectedProfile = profile

                showUnblockConfirmation = true
            }
            .font(.subheadline.weight(.medium))
            .buttonStyle(.bordered)
            .tint(.teal)
            .accessibilityLabel("Unblock \(profile.name)")
        }
        .padding(.vertical, 5)
    }

    // MARK: - Empty State

    private var emptyStateView: some View {

        ContentUnavailableView(
            "No Blocked Users",
            systemImage: "shield.checkered",
            description: Text(
                "Profiles you block will appear here."
            )
        )
    }
}
