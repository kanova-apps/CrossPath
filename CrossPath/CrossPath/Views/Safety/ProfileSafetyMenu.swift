//
//  ProfileSafetyMenu.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct ProfileSafetyMenu: View {

    @EnvironmentObject
    private var viewModel: DiscoveryViewModel

    let profile: UserProfile
    var source: String? = nil

    @State private var showBlockConfirmation = false

    @State private var showReport = false

    var body: some View {

        Menu {

            Button(role: .destructive) {

                showBlockConfirmation = true

            } label: {

                Label(
                    "Block User",
                    systemImage: "hand.raised"
                )
            }


            Button {

                showReport = true

            } label: {

                Label(
                    "Report User",
                    systemImage: "flag"
                )
            }


        } label: {

            Image(systemName: "ellipsis.circle")
                .font(.system(size: 20))
                .foregroundStyle(.secondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Profile safety options")
        .confirmationDialog(
            "Block \(profile.name)?",
            isPresented: $showBlockConfirmation,
            titleVisibility: .visible
        ) {

            Button(
                "Block User",
                role: .destructive
            ) {

                viewModel.blockProfile(profile)
            }

            Button("Cancel", role: .cancel) {}

        } message: {

            Text(
                """
                This profile will be removed from your \
                discovery, encounter history and favourites. \
                You can unblock this user in your profile settings.
                """
            )
        }
        .sheet(isPresented: $showReport) {

            NavigationStack {

                ReportUserView(profile: profile, source: source)
            }
            .environmentObject(viewModel)
        }
    }
}
