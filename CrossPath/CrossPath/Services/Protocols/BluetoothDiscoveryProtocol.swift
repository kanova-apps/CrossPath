//
//  BluetoothDiscoveryProtocol.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation
import Combine
import CoreBluetooth

@MainActor
protocol BluetoothDiscoveryProtocol: AnyObject {

    var nearbyUsers: [NearbyUser] { get }

    var isDiscovering: Bool { get }

    var bluetoothState: CBManagerState { get }

    var errorMessage: String? { get }

    // MARK: - Publishers

    var nearbyUsersPublisher:
        AnyPublisher<[NearbyUser], Never> { get }

    var isDiscoveringPublisher:
        AnyPublisher<Bool, Never> { get }

    var bluetoothStatePublisher:
        AnyPublisher<CBManagerState, Never> { get }

    var errorMessagePublisher:
        AnyPublisher<String?, Never> { get }

    // MARK: - Discovery

    func startDiscovery(profile: UserProfile)

    func stopDiscovery()

    func updateProfile(_ profile: UserProfile)

    // MARK: - Validation

    func validateProfile(
        _ profile: UserProfile
    ) -> String?
}
