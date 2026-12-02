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

        static let connectionCharacteristicUUID = CBUUID(
            string: "A7E10003-8B21-4C11-9A30-112233445566"
        )

        static let staleSignalInterval: TimeInterval = 30

        static let staleProfileInterval: TimeInterval = 45

        static let refreshInterval: TimeInterval = 5

        static let maximumProfileSize = BluetoothProfileCodec.maximumPayloadSize
        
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
    
    private let profileCodec = BluetoothProfileCodec()

    // Experimental connection transport (Debug builds only).
    private let connectionSubject = PassthroughSubject<ReceivedConnectionMessage, Never>()
    private let connectionWireCodec = BluetoothConnectionWireCodec()
    private let connectionSecurity = BluetoothConnectionSecurity()
    // Fail closed until the owning view model supplies its block policy.
    var isConnectionPeerBlocked: (UUID) -> Bool = { _ in true }
    private let connectionFramer = BluetoothMessageFramer()
    private let connectionAssembler = BluetoothMessageAssembler()
    private let connectionPeers = BluetoothPeerRegistry()
    private var connectionCharacteristics: [UUID: CBCharacteristic] = [:]
    private var connectionWrites: [UUID: ConnectionWrite] = [:]
    private var nextTransferID: UInt16 = 0
    private struct ConnectionWrite {
        let token: UUID
        let recipientID: UUID
        let characteristic: CBCharacteristic
        let frames: [Data]
        var index: Int
        let continuation: CheckedContinuation<Void, Error>
        let timeout: Task<Void, Never>
    }
    private static var experimentalConnectionsEnabled: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }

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

            profileData = try profileCodec.encode(profile)

            return true

        } catch {

            errorMessage = error.localizedDescription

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

        if Self.experimentalConnectionsEnabled {
            let connection = CBMutableCharacteristic(
                type: Configuration.connectionCharacteristicUUID,
                properties: [.write], value: nil, permissions: [.writeable]
            )
            service.characteristics = [characteristic, connection]
        } else {
            service.characteristics = [characteristic]
        }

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
        for id in Array(connectionWrites.keys) {
            finishConnectionWrite(id, error: ConnectionTransportError.cancelled)
        }
        connectionCharacteristics.removeAll()
        connectionPeers.reset()
        connectionAssembler.reset()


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
        finishConnectionWrite(peripheralID, error: ConnectionTransportError.peerUnavailable)
        connectionCharacteristics.removeValue(forKey: peripheralID)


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
        connectionPeers.prune()
        connectionAssembler.prune()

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
            Self.experimentalConnectionsEnabled ?
                [Configuration.profileCharacteristicUUID, Configuration.connectionCharacteristicUUID] :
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

        if Self.experimentalConnectionsEnabled,
           let connection = service.characteristics?.first(where: {
               $0.uuid == Configuration.connectionCharacteristicUUID && $0.properties.contains(.write)
           }) {
            connectionCharacteristics[peripheral.identifier] = connection
        }
        peripheral.readValue(for: characteristic)
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {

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

            let profile = try profileCodec.decode(data)
            if let previous = nearbyUsers.first(where: { $0.id == peripheralID }),
               previous.profile.id != profile.id {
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
    
    func validateProfile(
        _ profile: UserProfile
    ) -> String? {

        profileCodec.validate(profile)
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

// MARK: - Experimental Connection Transport

extension BluetoothDiscoveryService: ConnectionTransportProtocol {
    var receivedConnectionMessagePublisher: AnyPublisher<ReceivedConnectionMessage, Never> {
        connectionSubject.eraseToAnyPublisher()
    }

    private func connectionTarget(for profileID: UUID) -> (CBPeripheral, CBCharacteristic)? {
        guard Self.experimentalConnectionsEnabled, isDiscovering,
              centralManager.state == .poweredOn, peripheralManager.state == .poweredOn,
              currentProfile?.id != profileID else { return nil }
        let candidates = nearbyUsers.filter { $0.profile.id == profileID }
        // Ambiguous identities must not be routed arbitrarily.
        guard candidates.count == 1, let user = candidates.first,
              let peer = discoveredPeripherals[user.id], peer.state == .connected,
              let characteristic = connectionCharacteristics[user.id] else { return nil }
        return (peer, characteristic)
    }

    func canSendConnectionMessage(to profileID: UUID) -> Bool {
        guard !isConnectionPeerBlocked(profileID), let (peer, _) = connectionTarget(for: profileID) else { return false }
        return connectionWrites[peer.identifier] == nil
    }

    func sendConnectionMessage(_ message: ConnectionMessage) async throws {
        try Task.checkCancellation()
        guard Self.experimentalConnectionsEnabled, isDiscovering else { throw ConnectionTransportError.discoveryInactive }
        guard let localID = currentProfile?.id, message.senderID == localID,
              message.isValid, !message.isExpired(), !isConnectionPeerBlocked(message.recipientID) else { throw ConnectionTransportError.invalidMessage }
        guard let (peer, characteristic) = connectionTarget(for: message.recipientID) else {
            throw ConnectionTransportError.peerUnavailable
        }
        let id = peer.identifier
        guard connectionWrites[id] == nil else { throw ConnectionTransportError.deliveryFailed }
        let handshake = BluetoothPeerHandshake(profileID: localID, recipientID: message.recipientID)
        let maxSize = peer.maximumWriteValueLength(for: .withResponse)
        let first = try connectionWireCodec.encode(.handshake(handshake))
        let second = try connectionSecurity.encode(message, localProfileID: localID)
        nextTransferID &+= 1
        let a = try connectionFramer.frames(for: first, transferID: nextTransferID, maximumFrameSize: maxSize)
        nextTransferID &+= 1
        let b = try connectionFramer.frames(for: second, transferID: nextTransferID, maximumFrameSize: maxSize)
        let frames = a + b
        let token = UUID()
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                guard !Task.isCancelled else { continuation.resume(throwing: CancellationError()); return }
                let timeout = Task { @MainActor [weak self] in
                    do { try await Task.sleep(for: .seconds(ConnectionPolicy.deliveryTimeout)) } catch { return }
                    self?.abortConnectionWrite(id, token: token, error: ConnectionTransportError.deliveryTimeout)
                }
                connectionWrites[id] = ConnectionWrite(token: token, recipientID: message.recipientID, characteristic: characteristic,
                    frames: frames, index: 0, continuation: continuation, timeout: timeout)
                peer.writeValue(frames[0], for: characteristic, type: .withResponse)
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                self?.abortConnectionWrite(id, token: token, error: CancellationError())
            }
        }
    }

    private func finishConnectionWrite(_ id: UUID, error: Error? = nil) {
        guard let write = connectionWrites.removeValue(forKey: id) else { return }
        write.timeout.cancel()
        if let error { write.continuation.resume(throwing: error) }
        else { write.continuation.resume() }
    }

    private func abortConnectionWrite(_ id: UUID, token: UUID, error: Error) {
        guard connectionWrites[id]?.token == token else { return }
        finishConnectionWrite(id, error: error)
        // Disconnect so a late write callback cannot advance a subsequent transfer.
        if let peer = discoveredPeripherals[id] { disconnectPeripheral(peer) }
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        let id = peripheral.identifier
        guard isTrackedPeripheral(peripheral), var write = connectionWrites[id],
              write.characteristic === characteristic else { return }
        if isConnectionPeerBlocked(write.recipientID) { abortConnectionWrite(id, token: write.token, error: ConnectionTransportError.cancelled); return }
        if let error { abortConnectionWrite(id, token: write.token, error: error); return }
        write.index += 1
        guard write.index < write.frames.count else { finishConnectionWrite(id); return }
        connectionWrites[id] = write
        peripheral.writeValue(write.frames[write.index], for: characteristic, type: .withResponse)
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
        guard let first = requests.first else { return }
        // This protocol uses one ATT write per frame; reject batched writes.
        guard requests.count == 1, peripheral === peripheralManager,
              Self.experimentalConnectionsEnabled, isDiscovering,
              first.characteristic.uuid == Configuration.connectionCharacteristicUUID,
              first.offset == 0, let data = first.value, let localID = currentProfile?.id else {
            peripheral.respond(to: first, withResult: .requestNotSupported); return
        }
        let session = BluetoothPeerSessionID(transportID: first.central.identifier, role: .remoteCentral)
        do {
            if let complete = try connectionAssembler.receive(data, from: session.transportID) {
                if complete.first == ConnectionSignatureService.wireTag {
                    connectionPeers.prune()
                    guard let sender = connectionPeers.profileID(for: session),
                          !isConnectionPeerBlocked(sender), connectionTarget(for: sender) != nil else {
                        throw ConnectionTransportError.identityMismatch
                    }
                    let message = try connectionSecurity.verify(complete, expectedSender: sender, localProfileID: localID)
                    let received = try connectionPeers.validate(message, from: session, localProfileID: localID)
                    try connectionSecurity.pinVerifiedKey(from: complete, sender: sender, localProfileID: localID)
                    peripheral.respond(to: first, withResult: .success)
                    connectionSubject.send(received)
                    return
                }
                switch try connectionWireCodec.decode(complete) {
                case .handshake(let handshake):
                    guard handshake.isAddressed(to: localID),
                          !isConnectionPeerBlocked(handshake.profileID),
                          connectionTarget(for: handshake.profileID) != nil,
                          connectionPeers.associate(sessionID: session, profileID: handshake.profileID,
                            localProfileID: localID, supportsConnectionMessages: true) else {
                        throw ConnectionTransportError.identityMismatch
                    }
                case .message:
                    // Never accept legacy unsigned connection messages.
                    throw ConnectionTransportError.invalidMessage
                }
            }
            peripheral.respond(to: first, withResult: .success)
        } catch {
            connectionAssembler.removePeer(session.transportID)
            connectionPeers.remove(session)
            peripheral.respond(to: first, withResult: .unlikelyError)
        }
    }
}
