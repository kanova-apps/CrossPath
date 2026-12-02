//
//  BluetoothDiscoveryService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation
import Combine
@preconcurrency import CoreBluetooth

@MainActor
final class BluetoothDiscoveryService: NSObject, ObservableObject {

    // MARK: - Published State

    @Published private(set) var nearbyUsers: [NearbyUser] = []

    @Published private(set) var isDiscovering = false

    @Published private(set) var bluetoothState: CBManagerState = .unknown

    @Published private(set) var errorMessage: String?

    // MARK: - Bluetooth Configuration

    private enum Configuration {

        static let serviceUUID = CBUUID(
            string: "A7E10001-8B21-4C11-9A30-112233445566"
        )

        static let profileCharacteristicUUID = CBUUID(
            string: "A7E10002-8B21-4C11-9A30-112233445566"
        )

        static let staleUserInterval: TimeInterval = 30

        static let refreshInterval: TimeInterval = 5

        static let maximumProfileSize = 512
    }

    // MARK: - Bluetooth Managers

    private var centralManager: CBCentralManager!

    private var peripheralManager: CBPeripheralManager!

    private var profileCharacteristic: CBMutableCharacteristic?

    private var advertisedService: CBMutableService?

    // MARK: - Internal State

    private var currentProfile: UserProfile?

    private var profileData: Data?

    private var discoveredPeripherals: [UUID: CBPeripheral] = [:]

    private var remoteCharacteristics: [UUID: CBCharacteristic] = [:]

    private var signalStrengths: [UUID: Int] = [:]

    private var lastSeenDates: [UUID: Date] = [:]

    private var refreshTask: Task<Void, Never>?

    private var discoveryRequested = false

    // MARK: - Initialization

    override init() {
        super.init()

        centralManager = CBCentralManager(
            delegate: self,
            queue: .main
        )

        peripheralManager = CBPeripheralManager(
            delegate: self,
            queue: .main
        )
    }

    // MARK: - Public API

    func startDiscovery(profile: UserProfile) {
        errorMessage = nil

        guard profile.isValid else {
            errorMessage = "Please create your profile first."
            return
        }

        guard encodeProfile(profile) else {
            return
        }

        currentProfile = profile
        discoveryRequested = true

        activateDiscoveryIfPossible()
    }

    func stopDiscovery() {
        discoveryRequested = false
        isDiscovering = false

        stopBluetoothOperations()

        currentProfile = nil
        profileData = nil
    }

    func updateProfile(_ profile: UserProfile) {
        guard discoveryRequested else {
            return
        }

        guard profile.isValid else {
            stopDiscovery()
            errorMessage = "Your profile is incomplete."
            return
        }

        guard encodeProfile(profile) else {
            stopDiscovery()
            return
        }

        currentProfile = profile
    }

    // MARK: - Profile Encoding

    @discardableResult
    private func encodeProfile(
        _ profile: UserProfile
    ) -> Bool {
        do {
            let data = try JSONEncoder().encode(profile)

            guard data.count <= Configuration.maximumProfileSize else {
                errorMessage = """
                Your profile is too large for Bluetooth sharing. \
                Please shorten your biography or interests.
                """
                return false
            }

            profileData = data

            return true

        } catch {
            errorMessage = "Unable to encode your profile."

            return false
        }
    }

    // MARK: - Discovery Activation

    private func activateDiscoveryIfPossible() {
        guard discoveryRequested,
              profileData != nil,
              !isDiscovering else {
            return
        }

        guard centralManager.state == .poweredOn,
              peripheralManager.state == .poweredOn else {

            handleUnavailableBluetooth()

            return
        }

        errorMessage = nil

        configurePeripheralService()
    }

    private func handleUnavailableBluetooth() {
        let states = [
            centralManager.state,
            peripheralManager.state
        ]

        if states.contains(.unauthorized) {
            errorMessage = "Bluetooth permission is required."

        } else if states.contains(.poweredOff) {
            errorMessage = "Please enable Bluetooth."

        } else if states.contains(.unsupported) {
            errorMessage = "Bluetooth is not supported on this device."
        }
    }

    // MARK: - Central Scanning

    private func startScanning() {
        guard centralManager.state == .poweredOn,
              !centralManager.isScanning else {
            return
        }

        centralManager.scanForPeripherals(
            withServices: [
                Configuration.serviceUUID
            ],
            options: [
                CBCentralManagerScanOptionAllowDuplicatesKey: true
            ]
        )
    }

    // MARK: - Peripheral Configuration

    private func configurePeripheralService() {
        guard peripheralManager.state == .poweredOn,
              advertisedService == nil else {
            return
        }

        let characteristic = CBMutableCharacteristic(
            type: Configuration.profileCharacteristicUUID,
            properties: [.read],
            value: nil,
            permissions: [.readable]
        )

        let service = CBMutableService(
            type: Configuration.serviceUUID,
            primary: true
        )

        service.characteristics = [characteristic]

        profileCharacteristic = characteristic
        advertisedService = service

        peripheralManager.add(service)
    }

    private func startAdvertising() {
        guard peripheralManager.state == .poweredOn,
              discoveryRequested,
              !peripheralManager.isAdvertising else {
            return
        }

        peripheralManager.startAdvertising([
            CBAdvertisementDataServiceUUIDsKey: [
                Configuration.serviceUUID
            ]
        ])
    }

    // MARK: - Stop Bluetooth Operations

    private func stopBluetoothOperations() {
        refreshTask?.cancel()
        refreshTask = nil

        if centralManager.state == .poweredOn {
            centralManager.stopScan()

            for peripheral in discoveredPeripherals.values {
                centralManager.cancelPeripheralConnection(
                    peripheral
                )
            }
        }

        if peripheralManager.state == .poweredOn {
            peripheralManager.stopAdvertising()
            peripheralManager.removeAllServices()
        }

        profileCharacteristic = nil
        advertisedService = nil

        discoveredPeripherals.removeAll()
        remoteCharacteristics.removeAll()
        signalStrengths.removeAll()
        lastSeenDates.removeAll()

        nearbyUsers.removeAll()
    }

    // MARK: - Bluetooth State

    private func updateBluetoothState() {
        let centralState = centralManager.state
        let peripheralState = peripheralManager.state

        if centralState == .poweredOn {
            bluetoothState = peripheralState
        } else {
            bluetoothState = centralState
        }

        if centralState == .poweredOn,
           peripheralState == .poweredOn {

            activateDiscoveryIfPossible()

        } else {
            isDiscovering = false

            stopBluetoothOperations()

            if discoveryRequested {
                handleUnavailableBluetooth()
            }
        }
    }

    // MARK: - Nearby User Management

    private func updateNearbyUser(
        profile: UserProfile,
        peripheralID: UUID
    ) {
        guard isDiscovering else {
            return
        }

        let rssi = signalStrengths[peripheralID] ?? -100
        let now = Date()

        let user = NearbyUser(
            id: peripheralID,
            profile: profile,
            rssi: rssi,
            lastSeen: now,
            matchScore: 0
        )

        if let index = nearbyUsers.firstIndex(
            where: { $0.id == peripheralID }
        ) {
            nearbyUsers[index] = user
        } else {
            nearbyUsers.append(user)
        }

        lastSeenDates[peripheralID] = now
    }

    private func updateRSSI(
        _ rssi: Int,
        peripheralID: UUID
    ) {
        guard rssi < 0, rssi >= -127 else {
            return
        }

        let smoothedRSSI: Int

        if let previousRSSI = signalStrengths[peripheralID] {
            smoothedRSSI = Int(
                (
                    Double(previousRSSI) * 0.7 +
                    Double(rssi) * 0.3
                ).rounded()
            )
        } else {
            smoothedRSSI = rssi
        }

        let now = Date()

        signalStrengths[peripheralID] = smoothedRSSI
        lastSeenDates[peripheralID] = now

        if let index = nearbyUsers.firstIndex(
            where: { $0.id == peripheralID }
        ) {
            nearbyUsers[index].rssi = smoothedRSSI
            nearbyUsers[index].lastSeen = now
        }
    }

    private func removeNearbyUser(
        peripheralID: UUID
    ) {
        nearbyUsers.removeAll {
            $0.id == peripheralID
        }

        remoteCharacteristics.removeValue(
            forKey: peripheralID
        )

        signalStrengths.removeValue(
            forKey: peripheralID
        )

        lastSeenDates.removeValue(
            forKey: peripheralID
        )

        discoveredPeripherals.removeValue(
            forKey: peripheralID
        )
    }

    // MARK: - Refresh Task

    private func startRefreshTask() {
        refreshTask?.cancel()

        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(
                        for: .seconds(
                            Configuration.refreshInterval
                        )
                    )
                } catch {
                    return
                }

                guard let self,
                      self.isDiscovering else {
                    return
                }

                self.refreshNearbyUsers()
            }
        }
    }

    private func refreshNearbyUsers() {
        removeStaleUsers()

        for peripheral in discoveredPeripherals.values {

            guard peripheral.state == .connected else {
                continue
            }

            peripheral.readRSSI()

            if let characteristic =
                remoteCharacteristics[peripheral.identifier] {

                peripheral.readValue(
                    for: characteristic
                )
            }
        }
    }

    private func removeStaleUsers() {
        let now = Date()

        let expiredIDs = lastSeenDates.compactMap {
            id, lastSeen -> UUID? in

            let elapsed = now.timeIntervalSince(lastSeen)

            return elapsed > Configuration.staleUserInterval
                ? id
                : nil
        }

        for id in expiredIDs {

            if let peripheral = discoveredPeripherals[id] {
                centralManager.cancelPeripheralConnection(
                    peripheral
                )
            }

            removeNearbyUser(peripheralID: id)
        }
    }

    // MARK: - Connection Management

    private func connect(
        to peripheral: CBPeripheral
    ) {
        guard peripheral.state == .disconnected else {
            return
        }

        discoveredPeripherals[
            peripheral.identifier
        ] = peripheral

        peripheral.delegate = self

        centralManager.connect(
            peripheral,
            options: nil
        )
    }
}

// MARK: - CBCentralManagerDelegate

extension BluetoothDiscoveryService: CBCentralManagerDelegate {

    func centralManagerDidUpdateState(
        _ central: CBCentralManager
    ) {
        updateBluetoothState()
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        guard isDiscovering else {
            return
        }

        let peripheralID = peripheral.identifier

        updateRSSI(
            RSSI.intValue,
            peripheralID: peripheralID
        )

        lastSeenDates[peripheralID] = Date()

        if discoveredPeripherals[peripheralID] == nil {
            connect(to: peripheral)
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didConnect peripheral: CBPeripheral
    ) {
        guard isDiscovering,
              discoveredPeripherals[peripheral.identifier] != nil else {

            central.cancelPeripheralConnection(peripheral)

            return
        }

        peripheral.delegate = self

        peripheral.discoverServices([
            Configuration.serviceUUID
        ])
    }

    func centralManager(
        _ central: CBCentralManager,
        didFailToConnect peripheral: CBPeripheral,
        error: Error?
    ) {
        removeNearbyUser(
            peripheralID: peripheral.identifier
        )
    }

    func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: Error?
    ) {
        removeNearbyUser(
            peripheralID: peripheral.identifier
        )
    }
}

// MARK: - CBPeripheralDelegate

extension BluetoothDiscoveryService: CBPeripheralDelegate {

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {

        guard isDiscovering,
              discoveredPeripherals[peripheral.identifier] != nil else {
            return
        }

        guard error == nil,
              let service = peripheral.services?.first(
                  where: {
                      $0.uuid == Configuration.serviceUUID
                  }
              ) else {

            disconnectPeripheral(peripheral)

            return
        }

        peripheral.discoverCharacteristics(
            [Configuration.profileCharacteristicUUID],
            for: service
        )
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {

        guard isDiscovering,
              discoveredPeripherals[peripheral.identifier] != nil else {
            return
        }

        guard error == nil,
              let characteristic = service.characteristics?.first(
                  where: {
                      $0.uuid ==
                          Configuration.profileCharacteristicUUID
                  }
              ),
              characteristic.properties.contains(.read) else {

            disconnectPeripheral(peripheral)

            return
        }

        remoteCharacteristics[
            peripheral.identifier
        ] = characteristic

        peripheral.readValue(for: characteristic)
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard isDiscovering,
              discoveredPeripherals[peripheral.identifier] != nil,
              error == nil,
              characteristic.uuid ==
                Configuration.profileCharacteristicUUID,
              let data = characteristic.value,
              data.count <= Configuration.maximumProfileSize else {
            return
        }

        do {
            let profile = try JSONDecoder().decode(
                UserProfile.self,
                from: data
            )

            guard profile.isValid else {
                return
            }

            updateNearbyUser(
                profile: profile,
                peripheralID: peripheral.identifier
            )

        } catch {
            // Ignore incompatible or invalid remote profiles.
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didReadRSSI RSSI: NSNumber, error: Error?) {
        guard isDiscovering,
              discoveredPeripherals[peripheral.identifier] != nil,
              error == nil else {
            return
        }

        updateRSSI(
            RSSI.intValue,
            peripheralID: peripheral.identifier
        )
    }
}

// MARK: - CBPeripheralManagerDelegate

extension BluetoothDiscoveryService: CBPeripheralManagerDelegate {

    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        updateBluetoothState()
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: Error?) {
        guard discoveryRequested,
              service === advertisedService else {
            return
        }

        if let error {
            stopDiscovery()

            errorMessage = """
            Unable to configure Bluetooth: \
            \(error.localizedDescription)
            """

            return
        }

        startAdvertising()
    }

    func peripheralManagerDidStartAdvertising(_ peripheral: CBPeripheralManager, error: Error?) {
        guard discoveryRequested else {
            peripheral.stopAdvertising()
            return
        }

        if let error {
            stopDiscovery()

            errorMessage = """
            Unable to start discovery: \
            \(error.localizedDescription)
            """

            return
        }

        isDiscovering = true

        startScanning()
        startRefreshTask()
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveRead request: CBATTRequest) {
        guard request.characteristic.uuid ==
                Configuration.profileCharacteristicUUID else {

            peripheral.respond(
                to: request,
                withResult: .requestNotSupported
            )

            return
        }

        guard isDiscovering,
              let profileData else {

            peripheral.respond(
                to: request,
                withResult: .readNotPermitted
            )

            return
        }

        guard request.offset <= profileData.count else {

            peripheral.respond(
                to: request,
                withResult: .invalidOffset
            )

            return
        }

        request.value = profileData.subdata(
            in: request.offset..<profileData.count
        )

        peripheral.respond(
            to: request,
            withResult: .success
        )
    }
    
    private func disconnectPeripheral(_ peripheral: CBPeripheral) {

        if centralManager.state == .poweredOn {

            centralManager.cancelPeripheralConnection(
                peripheral
            )
        }

        removeNearbyUser(
            peripheralID: peripheral.identifier
        )
    }
    
    func validateProfile(_ profile: UserProfile) -> String? {

        guard profile.isValid else {
            return "Please enter your display name."
        }

        guard let data = try? JSONEncoder().encode(profile) else {
            return "Unable to encode your profile."
        }

        guard data.count <= Configuration.maximumProfileSize else {
            return """
            Your profile is too large for Bluetooth sharing. \
            Please shorten your biography or interests.
            """
        }

        return nil
    }
}
