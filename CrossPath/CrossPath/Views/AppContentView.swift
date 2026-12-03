//
//  AppContentView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct AppContentView: View {

    @EnvironmentObject
    private var viewModel: DiscoveryViewModel

    @State private var selectedTab: Tab = .discover

    private enum Tab: Hashable {

        case discover
        case encounters
        case connections
        case favourites
        case profile
    }

    var body: some View {

        TabView(selection: $selectedTab) {

            NavigationStack {

                DiscoveryView()
            }
            .tabItem {

                Label(
                    "Discover",
                    systemImage: "dot.radiowaves.left.and.right"
                )
            }
            .tag(Tab.discover)

            NavigationStack {

                EncountersView()
            }
            .tabItem {

                Label(
                    "Crossed Paths",
                    systemImage: "clock.arrow.circlepath"
                )
            }
            .tag(Tab.encounters)

            if viewModel.connectionsEnabled {
                NavigationStack { ConnectionsView() }
                    .tabItem { Label("Connections", systemImage: "person.2") }
                    .badge(viewModel.connectionSnapshot.incoming.count + viewModel.unreadChatCount)
                    .tag(Tab.connections)
            }

            NavigationStack {

                FavouritesView()
            }
            .tabItem {

                Label(
                    "Favourites",
                    systemImage: "heart"
                )
            }
            .tag(Tab.favourites)

            NavigationStack {

                ProfileView()
            }
            .tabItem {

                Label(
                    "Profile",
                    systemImage: "person.crop.circle"
                )
            }
            .tag(Tab.profile)
        }
        .tint(.teal)
        .onAppear {

            if !viewModel.profile.isValid {

                selectedTab = .profile
            }
        }
        .alert(
            "CrossPath",
            isPresented: Binding(
                get: {
                    viewModel.errorMessage != nil
                },
                set: { presented in

                    if !presented {

                        viewModel.dismissError()
                    }
                }
            )
        ) {

            Button("OK", role: .cancel) {

                viewModel.dismissError()
            }

        } message: {

            Text(viewModel.errorMessage ?? "")
        }
    }
}
