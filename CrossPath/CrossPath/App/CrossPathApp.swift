//
//  CrossPathApp.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI
import UIKit
import Combine

@main
struct CrossPathApp: App {

    @Environment(\.scenePhase)
    private var scenePhase

    @StateObject
    private var viewModel = DiscoveryViewModel()

    var body: some Scene {

        WindowGroup {

            AppContentView()
                .environmentObject(viewModel)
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
