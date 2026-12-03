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

    @AppStorage("crosspath.onboarding.completed.v1") private var onboardingCompleted = false

    @AppStorage(LegalAcceptanceStore.key) private var acceptedLegalVersion = 0

    @Environment(\.scenePhase) private var scenePhase

    @State private var selectedTab: Tab = .discover

    private enum Tab: Hashable {

        case discover
        case encounters
        case connections
        case favourites
        case profile
    }

    var body: some View {

        Group {
            if acceptedLegalVersion != LegalAcceptanceStore.currentVersion {
                LegalAcceptanceView {
                    LegalAcceptanceStore().acceptCurrentVersion()
                    acceptedLegalVersion = LegalAcceptanceStore.currentVersion
                    viewModel.configureConnections()
                }
            } else if !onboardingCompleted && !viewModel.profile.isValid {
                CrossPathOnboardingView {
                    selectedTab = .profile
                    onboardingCompleted = true
                }
            } else {
                mainTabs
            }
        }
        .tint(CrossPathTheme.accent)
    }

    private var mainTabs: some View {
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
        .tint(CrossPathTheme.accent)
        .onAppear {

            if !viewModel.profile.isValid {

                selectedTab = .profile
            }
        }
        .task(id: scenePhase) {
            guard scenePhase == .active, !Task.isCancelled else { return }
            viewModel.prepareBluetoothForMainScreen()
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
