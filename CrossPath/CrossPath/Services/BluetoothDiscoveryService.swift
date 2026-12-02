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

        static let staleSignalInterval: TimeInterval = 30

        static let staleProfileInterval: TimeInterval = 45

        static let refreshInterval: TimeInterval = 5

        static let maximumProfileSize = 512
        
        static let connectionRetryInterval: TimeInterval = 15
        
        static let connectionTimeout: TimeInterval = 15

        static let initialProfileTimeout: TimeInterval = 15
        
        static let nearbyUserUpdateInterval: TimeInterval = 5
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

    private var lastSignalDates: [UUID: Date] = [:]

    private var lastProfileReadDates: [UUID: Date] = [:]

    private var connectionRetryDates: [UUID: Date] = [:]
    
    private var connectionStartedDates: [UUID: Date] = [:]

    private var connectionEstablishedDates: [UUID: Date] = [:]
    
    private var pendingDisconnections: Set<UUID> = []
    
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

        // MARK: - Stop Refresh Task

        refreshTask?.cancel()

        refreshTask = nil

        // MARK: - Stop Central Operations

        if centralManager.state == .poweredOn {

            centralManager.stopScan()

            for peripheral in discoveredPeripherals.values {

                guard peripheral.state != .disconnected else {
                    continue
                }

                pendingDisconnections.insert(
                    peripheral.identifier
                )

                centralManager.cancelPeripheralConnection(
                    peripheral
                )
            }

        } else {

            pendingDisconnections.removeAll()
        }

        // MARK: - Stop Peripheral Operations

        if peripheralManager.state == .poweredOn {

            peripheralManager.stopAdvertising()

            peripheralManager.removeAllServices()
        }

        profileCharacteristic = nil

        advertisedService = nil

        // MARK: - Clear Peripheral Tracking

        discoveredPeripherals.removeAll()

        remoteCharacteristics.removeAll()

        signalStrengths.removeAll()

        // MARK: - Clear Freshness Tracking

        lastSignalDates.removeAll()

        lastProfileReadDates.removeAll()

        // MARK: - Clear Connection Tracking

        connectionStartedDates.removeAll()

        connectionEstablishedDates.removeAll()

        connectionRetryDates.removeAll()

        // MARK: - Clear Nearby Users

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

        lastProfileReadDates[peripheralID] = now

        connectionEstablishedDates.removeValue(
            forKey: peripheralID
        )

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
            let existingUser = nearbyUsers[index]

            let profileChanged = existingUser.profile != profile

            let rssiChanged = existingUser.rssi != rssi

            let timestampExpired = now.timeIntervalSince(
                existingUser.lastSeen
            ) >= Configuration.nearbyUserUpdateInterval

            guard profileChanged ||
                  rssiChanged ||
                  timestampExpired else {
                return
            }

            nearbyUsers[index] = user

        } else {

            nearbyUsers.append(user)
        }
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

        lastSignalDates[peripheralID] = now

        guard let index = nearbyUsers.firstIndex(
            where: { $0.id == peripheralID }
        ) else {
            return
        }

        let existingUser = nearbyUsers[index]

        let rssiChanged = existingUser.rssi != smoothedRSSI

        let timestampExpired = now.timeIntervalSince(
            existingUser.lastSeen
        ) >= Configuration.nearbyUserUpdateInterval

        guard rssiChanged || timestampExpired else {
            return
        }

        var updatedUser = existingUser

        updatedUser.rssi = smoothedRSSI

        updatedUser.lastSeen = now

        nearbyUsers[index] = updatedUser
    }

    private func removeNearbyUser(peripheralID: UUID) {

        if let index = nearbyUsers.firstIndex(where: { $0.id == peripheralID }) {
            nearbyUsers.remove(at: index)
        }

        discoveredPeripherals.removeValue(
            forKey: peripheralID
        )

        remoteCharacteristics.removeValue(
            forKey: peripheralID
        )

        signalStrengths.removeValue(
            forKey: peripheralID
        )

        lastSignalDates.removeValue(
            forKey: peripheralID
        )

        lastProfileReadDates.removeValue(
            forKey: peripheralID
        )

        connectionStartedDates.removeValue(
            forKey: peripheralID
        )

        connectionEstablishedDates.removeValue(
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

        removeExpiredRetryDates()

        let now = Date()

        let expiredIDs = discoveredPeripherals.keys.filter { id in

            // MARK: - Connection Timeout

            if hasConnectionTimedOut(
                peripheralID: id,
                now: now
            ) {
                return true
            }

            // MARK: - Signal Freshness

            guard let lastSignal = lastSignalDates[id] else {
                return true
            }

            let signalElapsed = now.timeIntervalSince(
                lastSignal
            )

            if signalElapsed >= Configuration.staleSignalInterval {

                return true
            }

            // MARK: - Profile Freshness

            if let lastProfileRead = lastProfileReadDates[id] {

                let profileElapsed = now.timeIntervalSince(
                    lastProfileRead
                )

                if profileElapsed >= Configuration.staleProfileInterval {

                    return true
                }
            }

            return false
        }

        for id in expiredIDs {

            if let peripheral = discoveredPeripherals[id] {

                disconnectPeripheral(peripheral)

            } else {

                removeNearbyUser(peripheralID: id)
            }
        }
    }

    // MARK: - Connection Management

    private func connect(to peripheral: CBPeripheral) {

        let peripheralID = peripheral.identifier

        guard isDiscovering,
              centralManager.state == .poweredOn,
              peripheral.state == .disconnected,
              discoveredPeripherals[peripheralID] == nil,
              !pendingDisconnections.contains(peripheralID),
              canRetryConnection(for: peripheralID) else {
            return
        }

        discoveredPeripherals[peripheralID] = peripheral

        connectionStartedDates[peripheralID] = .now

        connectionEstablishedDates.removeValue(
            forKey: peripheralID
        )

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

        if central.state != .poweredOn {

            pendingDisconnections.removeAll()
        }

        updateBluetoothState()
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {

        guard central === centralManager,
              isDiscovering else {
            return
        }

        let peripheralID = peripheral.identifier

        guard !pendingDisconnections.contains(peripheralID),
              canRetryConnection(for: peripheralID) else {
            return
        }

        updateRSSI(
            RSSI.intValue,
            peripheralID: peripheralID
        )

        lastSignalDates[peripheralID] = .now

        if discoveredPeripherals[peripheralID] == nil {

            connect(to: peripheral)
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {

        guard central === centralManager else {
            return
        }

        let peripheralID = peripheral.identifier

        guard isTrackedPeripheral(peripheral),
              !pendingDisconnections.contains(peripheralID),
              connectionStartedDates[peripheralID] != nil else {

            pendingDisconnections.insert(peripheralID)

            central.cancelPeripheralConnection(peripheral)

            return
        }

        connectionStartedDates.removeValue(
            forKey: peripheralID
        )

        connectionEstablishedDates[peripheralID] = .now

        lastSignalDates[peripheralID] = .now

        peripheral.discoverServices(
            [Configuration.serviceUUID]
        )
    }

    func centralManager(
        _ central: CBCentralManager,
        didFailToConnect peripheral: CBPeripheral,
        error: Error?
    ) {

        guard central === centralManager else {
            return
        }

        let peripheralID = peripheral.identifier

        if pendingDisconnections.remove(peripheralID) != nil {
            return
        }

        guard isTrackedPeripheral(peripheral) else {
            return
        }

        scheduleConnectionRetry(
            for: peripheralID
        )

        removeNearbyUser(
            peripheralID: peripheralID
        )
    }

    func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: Error?
    ) {

        guard central === centralManager else {
            return
        }

        let peripheralID = peripheral.identifier

        if pendingDisconnections.remove(peripheralID) != nil {
            return
        }

        guard isTrackedPeripheral(peripheral) else {
            return
        }

        if error != nil {

            scheduleConnectionRetry(
                for: peripheralID
            )
        }

        removeNearbyUser(
            peripheralID: peripheralID
        )
    }
}

// MARK: - CBPeripheralDelegate

extension BluetoothDiscoveryService: CBPeripheralDelegate {

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {

        guard isTrackedPeripheral(peripheral),
              peripheral.state == .connected else {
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

        guard isTrackedPeripheral(peripheral),
              peripheral.state == .connected,
              service.uuid == Configuration.serviceUUID else {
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

        let peripheralID = peripheral.identifier

        // MARK: - Validate Connection

        guard isTrackedPeripheral(peripheral),
              peripheral.state == .connected else {
            return
        }

        // MARK: - Validate Characteristic

        guard characteristic.uuid ==
                Configuration.profileCharacteristicUUID,
              remoteCharacteristics[peripheralID] === characteristic else {
            return
        }

        // MARK: - Validate Response

        guard error == nil,
              let data = characteristic.value,
              !data.isEmpty,
              data.count <= Configuration.maximumProfileSize else {

            disconnectPeripheral(peripheral)

            return
        }

        // MARK: - Decode Profile

        do {

            let profile = try JSONDecoder().decode(
                UserProfile.self,
                from: data
            )

            guard profile.isValid else {

                disconnectPeripheral(peripheral)

                return
            }

            updateNearbyUser(
                profile: profile,
                peripheralID: peripheralID
            )

        } catch {

            disconnectPeripheral(peripheral)
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didReadRSSI RSSI: NSNumber,
        error: Error?
    ) {

        guard isTrackedPeripheral(peripheral),
              peripheral.state == .connected,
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

        let peripheralID = peripheral.identifier

        guard discoveredPeripherals[peripheralID] === peripheral else {
            return
        }

        if isDiscovering {

            scheduleConnectionRetry(
                for: peripheralID
            )
        }

        if centralManager.state == .poweredOn,
           peripheral.state != .disconnected {

            pendingDisconnections.insert(peripheralID)

            centralManager.cancelPeripheralConnection(
                peripheral
            )
        }

        removeNearbyUser(
            peripheralID: peripheralID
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
    
    
    // MARK: - Connection Retry

    private func scheduleConnectionRetry(
        for peripheralID: UUID
    ) {

        connectionRetryDates[peripheralID] = Date()
            .addingTimeInterval(
                Configuration.connectionRetryInterval
            )
    }

    private func canRetryConnection(
        for peripheralID: UUID
    ) -> Bool {

        guard let retryDate = connectionRetryDates[peripheralID] else {
            return true
        }

        guard Date() >= retryDate else {
            return false
        }

        connectionRetryDates.removeValue(
            forKey: peripheralID
        )

        return true
    }

    private func removeExpiredRetryDates() {

        let now = Date()

        connectionRetryDates = connectionRetryDates.filter {
            $0.value > now
        }
    }
    
    // MARK: - Connection Timeout

    private func hasConnectionTimedOut(peripheralID: UUID, now: Date) -> Bool {

        if let startedAt = connectionStartedDates[peripheralID] {

            let elapsed = now.timeIntervalSince(
                startedAt
            )

            if elapsed >= Configuration.connectionTimeout {

                return true
            }
        }

        if let connectedAt = connectionEstablishedDates[peripheralID],
           lastProfileReadDates[peripheralID] == nil {

            let elapsed = now.timeIntervalSince(
                connectedAt
            )

            if elapsed >= Configuration.initialProfileTimeout {

                return true
            }
        }

        return false
    }
    
    // MARK: - Peripheral Validation

    private func isTrackedPeripheral(
        _ peripheral: CBPeripheral
    ) -> Bool {

        guard isDiscovering else {
            return false
        }

        return discoveredPeripherals[
            peripheral.identifier
        ] === peripheral
    }
}



// MARK: - BluetoothDiscoveryProtocol

extension BluetoothDiscoveryService: BluetoothDiscoveryProtocol {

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
}
