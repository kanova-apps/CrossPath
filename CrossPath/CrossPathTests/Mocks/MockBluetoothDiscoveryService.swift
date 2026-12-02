//
//  MockBluetoothDiscoveryService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation
import Combine
import CoreBluetooth

@testable import CrossPath

@MainActor
final class MockBluetoothDiscoveryService:
    BluetoothDiscoveryProtocol {

    // MARK: - State

    @Published private(set)
    var nearbyUsers: [NearbyUser] = []

    @Published private(set)
    var isDiscovering = false

    @Published private(set)
    var bluetoothState: CBManagerState = .poweredOn

    @Published private(set)
    var errorMessage: String?

    // MARK: - Tracking

    private(set) var startCallCount = 0

    private(set) var stopCallCount = 0

    private(set) var updateProfileCallCount = 0

    private(set) var currentProfile: UserProfile?

    var automaticallyStartDiscovery = true

    // MARK: - Publishers

    var nearbyUsersPublisher:
        AnyPublisher<[NearbyUser], Never> {

        $nearbyUsers.eraseToAnyPublisher()
    }

    var isDiscoveringPublisher:
        AnyPublisher<Bool, Never> {

        $isDiscovering.eraseToAnyPublisher()
    }

    var bluetoothStatePublisher:
        AnyPublisher<CBManagerState, Never> {

        $bluetoothState.eraseToAnyPublisher()
    }

    var errorMessagePublisher:
        AnyPublisher<String?, Never> {

        $errorMessage.eraseToAnyPublisher()
    }

    // MARK: - Discovery Actions

    func startDiscovery(profile: UserProfile) {

        startCallCount += 1

        currentProfile = profile

        guard bluetoothState == .poweredOn else {
            return
        }

        if automaticallyStartDiscovery {

            isDiscovering = true
        }
    }

    func stopDiscovery() {

        stopCallCount += 1

        isDiscovering = false

        nearbyUsers.removeAll()

        currentProfile = nil
    }

    func updateProfile(_ profile: UserProfile) {

        updateProfileCallCount += 1

        currentProfile = profile
    }

    // MARK: - Simulation

    func simulateDiscoveryStarted() {

        isDiscovering = true
    }

    func simulateDiscoveryStopped() {

        isDiscovering = false

        nearbyUsers.removeAll()
    }

    func simulateNearbyUsers(
        _ users: [NearbyUser]
    ) {

        nearbyUsers = users
    }

    func simulateBluetoothState(
        _ state: CBManagerState
    ) {

        bluetoothState = state
    }

    func simulateError(_ message: String) {

        errorMessage = message
    }

    func clearError() {

        errorMessage = nil
    }

    // MARK: - Reset

    func reset() {

        nearbyUsers.removeAll()

        isDiscovering = false

        bluetoothState = .poweredOn

        errorMessage = nil

        currentProfile = nil

        startCallCount = 0

        stopCallCount = 0

        updateProfileCallCount = 0

        automaticallyStartDiscovery = true
    }
    
    // MARK: - Validation

    func validateProfile(
        _ profile: UserProfile
    ) -> String? {

        guard profile.isValid else {

            return "Please enter your display name."
        }

        guard let data = try? JSONEncoder().encode(profile) else {

            return "Unable to encode your profile."
        }

        guard data.count <= 512 else {

            return """
                Your profile is too large for Bluetooth sharing. \
                Please shorten your biography or interests.
                """
        }

        return nil
    }
}


