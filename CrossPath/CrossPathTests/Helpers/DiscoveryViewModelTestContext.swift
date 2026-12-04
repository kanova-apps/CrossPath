//
//  DiscoveryViewModelTestContext.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import XCTest
import Combine
import Foundation

@testable import CrossPath

@MainActor
final class DiscoveryViewModelTestContext {

    let suiteName: String

    let defaults: UserDefaults

    let bluetoothService: MockBluetoothDiscoveryService

    let matchingCoordinator: MockIntelligentMatchingCoordinator

    let viewModel: DiscoveryViewModel

    init() {

        let suiteName =
            "CrossPathTests.\(UUID().uuidString)"

        guard let defaults = UserDefaults(
            suiteName: suiteName
        ) else {

            fatalError("Unable to create test UserDefaults.")
        }

        defaults.removePersistentDomain(
            forName: suiteName
        )

        let bluetoothService =
            MockBluetoothDiscoveryService()

        let matchingCoordinator =
            MockIntelligentMatchingCoordinator()

        self.suiteName = suiteName

        self.defaults = defaults

        self.bluetoothService = bluetoothService

        self.matchingCoordinator = matchingCoordinator

        self.viewModel = DiscoveryViewModel(

            discoveryService: bluetoothService,

            profileStore: ProfileStore(
                defaults: defaults
            ),

            sessionService: DiscoverySessionService(),

            encounterService: EncounterService(
                store: EncounterStore(
                    defaults: defaults
                )
            ),

            favouriteService: FavouriteService(
                store: FavouriteStore(
                    defaults: defaults
                )
            ),

            blockedProfileService: BlockedProfileService(
                store: BlockedProfileStore(
                    defaults: defaults
                )
            ),

            intelligentMatchingCoordinator:
                matchingCoordinator
        )
    }

    // MARK: - Cleanup

    func cleanUp() {

        viewModel.stopDiscovery()

        defaults.removePersistentDomain(
            forName: suiteName
        )
    }
}
