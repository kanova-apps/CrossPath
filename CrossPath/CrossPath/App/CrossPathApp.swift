//
//  CrossPathApp.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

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

                        viewModel.validateDiscoverySession()

                        viewModel.refreshEncounters()

                    case .background:

                        viewModel.persistEncounters()

                        viewModel.persistFavourites()

                    case .inactive:

                        break

                    @unknown default:

                        break
                    }
                }
        }
    }
}
