//
//  CrossPathApp.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI
import UIKit
import Combine
import UserNotifications

@main
struct CrossPathApp: App {

    @Environment(\.scenePhase)
    private var scenePhase

    @StateObject
    private var viewModel = DiscoveryViewModel()
    
    @StateObject
    private var authentication = AuthenticationViewModel()

    private let notificationDelegate = CrossPathNotificationDelegate()

    var body: some Scene {
        WindowGroup {
            Group {
                if viewModel.personalDataResetInProgress {

                    ResetRecoveryView()

                } else {

                    CrossPathLaunchView {
                        AppContentView()
                    }

                }
            }
            .environmentObject(viewModel)
            .environmentObject(authentication)
            #if DEBUG || CROSSPATH_BETA || CROSSPATH_PRODUCTION_NETWORKING
            .task {
                await authentication.observe()
            }
            .onOpenURL { url in
                Task { await authentication.handleCallback(url) }
            }
            .sheet(isPresented: Binding(
                get: { authentication.recovery && authentication.codePurpose == nil },
                set: { _ in }
            )) {
                NavigationStack { CloudAccountView() }
                    .environmentObject(authentication)
                    .interactiveDismissDisabled()
            }
            #endif
            .onAppear {
                UNUserNotificationCenter.current().delegate =
                    notificationDelegate
            }
            .onChange(of: scenePhase) { _, newPhase in
                switch newPhase {

                case .active:
                    viewModel.handleApplicationDidBecomeActive()

                case .background:
                    viewModel.handleApplicationDidEnterBackground()

                case .inactive:
                    break

                @unknown default:
                    break
                }
            }
            .onReceive(
                NotificationCenter.default.publisher(
                    for: UIApplication.didReceiveMemoryWarningNotification
                )
            ) { _ in
                viewModel.handleMemoryWarning()
            }
        }
    }
}

// MARK: - Reset Recovery

private struct ResetRecoveryView: View {

    @EnvironmentObject
    private var viewModel: DiscoveryViewModel

    @State private var error = ""

    var body: some View {
        VStack(spacing: 16) {

            if viewModel.personalDataResetCompleted {

                Text("Local data deleted")
                    .font(.headline)

                Text("Close and reopen CrossPath to start fresh.")

            } else {

                Text("Finish deleting local data")
                    .font(.headline)

                Text("Discovery is disabled until deletion finishes.")

                Button("Retry deletion", role: .destructive) {
                    do {
                        try viewModel.deletePersonalData()
                        error = ""
                    } catch {
                        self.error = error.localizedDescription
                    }
                }

                if !error.isEmpty {
                    Text(error)
                        .foregroundStyle(.red)
                }
            }
        }
        .padding()
    }
}
