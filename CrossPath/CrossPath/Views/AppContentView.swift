//
//  AppContentView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI
import Combine
import Supabase

struct AppContentView: View {

    @EnvironmentObject
    private var viewModel: DiscoveryViewModel

    @AppStorage("crosspath.onboarding.completed.v1") private var onboardingCompleted = false

    @AppStorage(LegalAcceptanceStore.key) private var acceptedLegalVersion = 0

    @Environment(\.scenePhase) private var scenePhase

    @EnvironmentObject private var authentication: AuthenticationViewModel
    @StateObject private var cloudActivity = CloudActivityStore()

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
                    .badge(viewModel.connectionSnapshot.incoming.count + viewModel.unreadChatCount + cloudActivity.total)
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
        .environmentObject(cloudActivity)
        .task(id: CloudActivityTaskKey(active: scenePhase == .active, signedIn: authentication.signedIn, email: authentication.email, recovery: authentication.recovery)) {
            guard NetworkingBuildConfiguration.experimentalDiscoveryEnabled, authentication.signedIn, !authentication.recovery else { cloudActivity.reset(); return }
            guard scenePhase == .active else { return }
            await cloudActivity.observe(notifications: viewModel.smartNotifications)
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


private struct CloudActivityTaskKey: Equatable {
    let active: Bool
    let signedIn: Bool
    let email: String?
    let recovery: Bool
}

// Foreground-only, bounded, device-session activity. No message bodies stored.
@MainActor final class CloudActivityStore: ObservableObject {
    private struct Incoming: Decodable {
        let id: UUID
        let connection_id: UUID
    }
    @Published private(set) var pending = 0
    @Published private(set) var unread: [UUID: Int] = [:]
    private var account: UUID?
    private var messages: [Incoming] = []
    private var read = Set<UUID>()
    private var previousRequests = Set<UUID>()
    private var previousMessages = Set<UUID>()
    private var initialized = false
    private var generation = 0
    var total: Int { pending + unread.values.reduce(0, +) }

    func reset() {
        generation += 1
        account = nil; pending = 0; unread = [:]; messages = []; read = []
        previousRequests = []; previousMessages = []; initialized = false
    }
    func markRead(account user: UUID, ids: [UUID]) {
        guard account == user else { return }
        read.formUnion(ids)
        recount()
    }
    private func recount() {
        let counts = Dictionary(grouping: messages.filter { !read.contains($0.id) }, by: { $0.connection_id }).mapValues { $0.count }
        if unread != counts { unread = counts }
    }
    func observe(notifications: SmartNotificationService) async {
        generation += 1
        let run = generation
        guard let client = SupabaseClientProvider.shared.client else { reset(); return }
        var failures = 0
        while !Task.isCancelled, generation == run {
            do {
                let user = try await client.auth.session.user.id
                guard !Task.isCancelled, generation == run else { return }
                if account != user {
                    account = user; pending = 0; unread = [:]; messages = []; read = []
                    previousRequests = []; previousMessages = []; initialized = false
                }
                let requests: [CloudConnectionRow] = try await client.from("crosspath_connections").select("id,sender,recipient,status").eq("recipient", value: user.uuidString).eq("status", value: "pending").limit(100).execute().value
                let incoming: [Incoming] = try await client.from("crosspath_messages").select("id,connection_id").neq("sender", value: user.uuidString).order("created_at", ascending: false).limit(100).execute().value
                guard !Task.isCancelled, generation == run, try await client.auth.session.user.id == user, generation == run, !Task.isCancelled else { return }
                let requestIDs = Set(requests.map(\.id))
                let messageIDs = Set(incoming.map(\.id))
                if initialized {
                    for id in requestIDs.subtracting(previousRequests) { notifications.notify(.request, localID: user, subjectID: id) }
                    let newMessages = incoming.filter { !previousMessages.contains($0.id) && !read.contains($0.id) }
                    for connection in Set(newMessages.map(\.connection_id)) { notifications.notify(.chat, localID: user, subjectID: connection) }
                }
                initialized = true; previousRequests = requestIDs; previousMessages = messageIDs
                failures = 0
                if pending != requests.count { pending = requests.count }; messages = incoming
                read.formIntersection(messageIDs)
                recount()
            } catch {
                guard !Task.isCancelled, generation == run else { return }
                failures = min(failures + 1, 3)
                // Do not retain another account's activity after auth failure.
                if (try? await client.auth.session.user.id) != account { reset(); return }
            }
            do { try await Task.sleep(for: .seconds(15 * (1 << failures))) } catch { return }
        }
    }
}
