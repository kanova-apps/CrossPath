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

    private var centralManager: CBCentralManager?

    private var peripheralManager: CBPeripheralManager?

    private var profileCharacteristic: CBMutableCharacteristic?

    private var advertisedService: CBMutableService?
    
    private let profileCodec = BluetoothProfileCodec()
    private var securePeripheralEndpoint = SecureBluetoothPeripheralEndpoint()
    private var secureCentralEndpoints: [UUID: SecureBluetoothCentralEndpoint] = [:]
    private var secureCharacteristics: [UUID: CBCharacteristic] = [:]
    private let bootstrapUUID = CBUUID(string: "A7E10005-8B21-4C11-9A30-112233445566")
    private var bootstrapCharacteristic: CBMutableCharacteristic?
    private var remoteBootstrapCharacteristics: [UUID: CBCharacteristic] = [:]
    private var pendingBootstrap: [UUID: PublicIdentityBootstrap] = [:]
    private var incomingBootstrap: [UUID: PublicIdentityBootstrap] = [:]
    private var incomingBootstrapDeadlines: [UUID: ContinuousClock.Instant] = [:]
    private var lastSecureRefresh = ContinuousClock.now
    private var secureSubscribers: [UUID: CBCentral] = [:]
    // Binding policy is deliberately supplied by the next integration step.
    // Never infer authenticated identity from a legacy profile or BLE identifier.
    var onSecurePlaintext: ((UUID, Data) -> Void)?
    var onContact: ((UUID, ContactExchange) -> Void)?
    // Fail closed until the chat service supplies a live accepted-connection policy.
    var isChatAuthorized: (UUID, UUID) -> Bool = { _, _ in false }
    var onChat: ((UUID, BluetoothChatMessage) -> Void)?
    
    private func makeVerifiedLink(peerID: UUID, transportID: UUID, initiator: Bool) -> SecureBluetoothLink? {
        guard let local = currentProfile?.id else { return nil }
        return SecureBluetoothPeerBinding.makeLink(local: local, peer: peerID, transportID: transportID,
            initiator: initiator, isBlocked: { [weak self] id in self?.isConnectionPeerBlocked(id) ?? true })
    }

    func attachVerifiedSecureCentral(peripheralID: UUID, peerID: UUID) -> Bool {
        attachSecureCentral(peripheralID: peripheralID, peerID: peerID, bootstrap: nil)
    }

    private func attachSecureCentral(peripheralID: UUID, peerID: UUID, bootstrap: PublicIdentityBootstrap?) -> Bool {
        guard Self.secureDiscoveryEnabled, isDiscovering,
              secureCentralEndpoints[peripheralID] == nil,
              let peripheral = discoveredPeripherals[peripheralID], peripheral.state == .connected,
              let characteristic = secureCharacteristics[peripheralID],
              let link = bootstrap.flatMap({ makeBootstrapLink($0, transportID: peripheralID, initiator: true) }) ?? (bootstrap == nil ? makeVerifiedLink(peerID: peerID, transportID: peripheralID, initiator: true) : nil) else { return false }
        let endpoint = SecureBluetoothCentralEndpoint(peripheral: peripheral, characteristic: characteristic,
            link: link, localProfileData: { [weak self] in self?.profileData },
            onPlaintext: { [weak self, weak peripheral] data in
                guard let self, let peripheral else { return }
                guard let profile = try? self.profileCodec.decode(data), profile.id == peerID,
                      !self.isConnectionPeerBlocked(peerID) else {
                    self.disconnectPeripheral(peripheral); return
                }
                self.updateNearbyUser(profile: profile, peripheralID: peripheralID)
            },
            onConnection: { [weak self] message in self?.receiveSecureConnection(message, peer: peerID) },
            onContact: { [weak self] contact in self?.receiveContact(contact, peer: peerID) },
            onChat: { [weak self] message in self?.receiveChat(message, peer: peerID) },
            onFailure: { [weak self, weak peripheral] _ in
                guard let self, let peripheral else { return }
                self.disconnectPeripheral(peripheral)
            })
        secureCentralEndpoints[peripheralID] = endpoint
        endpoint.start()
        return secureCentralEndpoints[peripheralID] === endpoint
    }

    private func makeBootstrapLink(_ bootstrap: PublicIdentityBootstrap, transportID: UUID, initiator: Bool) -> SecureBluetoothLink? {
        guard let local = currentProfile?.id else { return nil }
        return try? SecureBluetoothPeerBinding.makeBootstrapLink(local: local, bootstrap: bootstrap,
            transportID: transportID, initiator: initiator, isBlocked: { [weak self] in self?.isConnectionPeerBlocked($0) ?? true })
    }

    func attachVerifiedSecurePeripheral(centralID: UUID, peerID: UUID) -> Bool {
        guard Self.secureDiscoveryEnabled, isDiscovering,
              let central = secureSubscribers[centralID],
              let link = makeVerifiedLink(peerID: peerID, transportID: centralID, initiator: false) else { return false }
        return securePeripheralEndpoint.bind(central, link: link)
    }


    // Connection transport; legacy signed-only routing remains disabled.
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
    private static var secureDiscoveryEnabled: Bool {
        NetworkingBuildConfiguration.secureDiscoveryEnabled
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

    func prepareBluetooth() {
        guard centralManager == nil, peripheralManager == nil else { return }

        centralManager = CBCentralManager(
            delegate: self,
            queue: nil,
            options: [
                CBCentralManagerOptionShowPowerAlertKey: false
            ]
        )

        peripheralManager = CBPeripheralManager(
            delegate: self,
            queue: nil,
            options: [
                CBPeripheralManagerOptionShowPowerAlertKey: false
            ]
        )
        
        updateBluetoothState()
    }

    // MARK: - Public API

    func startDiscovery(profile: UserProfile) {
        errorMessage = nil
        guard Self.secureDiscoveryEnabled else {
            errorMessage = "Secure discovery is not available in this build."
            return
        }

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

        guard let centralManager, let peripheralManager,
              centralManager.state == .poweredOn,
              peripheralManager.state == .poweredOn else {

            handleUnavailableBluetooth()

            return
        }

        errorMessage = nil

        configurePeripheralService()
    }

    private func handleUnavailableBluetooth() {
        let states = [
            centralManager?.state ?? .unknown,
            peripheralManager?.state ?? .unknown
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
        guard let centralManager, centralManager.state == .poweredOn,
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
        guard let peripheralManager, peripheralManager.state == .poweredOn,
              advertisedService == nil else {
            return
        }

        // Fail closed: never register legacy readable profiles or signed-only writes.
        guard Self.secureDiscoveryEnabled else { return }
        let service = CBMutableService(type: Configuration.serviceUUID, primary: true)
        let bootstrap = CBMutableCharacteristic(type: bootstrapUUID, properties: [.read, .write], value: nil, permissions: [.readable, .writeable])
        bootstrapCharacteristic = bootstrap
        service.characteristics = [securePeripheralEndpoint.characteristic, bootstrap]
        profileCharacteristic = nil
        advertisedService = service

        peripheralManager.add(service)
    }

    private func startAdvertising() {
        guard let peripheralManager, peripheralManager.state == .poweredOn,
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
        for endpoint in secureCentralEndpoints.values { endpoint.close() }
        secureCentralEndpoints.removeAll()
        secureCharacteristics.removeAll()
        secureSubscribers.removeAll()
        bootstrapCharacteristic = nil
        remoteBootstrapCharacteristics.removeAll()
        pendingBootstrap.removeAll()
        incomingBootstrap.removeAll()
        incomingBootstrapDeadlines.removeAll()
        securePeripheralEndpoint.reset()
        securePeripheralEndpoint = SecureBluetoothPeripheralEndpoint()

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

        if let centralManager, centralManager.state == .poweredOn {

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

        if let peripheralManager, peripheralManager.state == .poweredOn {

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
        guard let centralManager, let peripheralManager else { return }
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
        secureCentralEndpoints.removeValue(forKey: peripheralID)?.close()
        secureCharacteristics.removeValue(forKey: peripheralID)
        remoteBootstrapCharacteristics.removeValue(forKey: peripheralID)
        pendingBootstrap.removeValue(forKey: peripheralID)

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

                guard !Task.isCancelled, let self,
                      self.isDiscovering else {
                    return
                }

                self.refreshNearbyUsers()
            }
        }
    }

    private func pruneIncomingBootstrap() {
        let now = ContinuousClock.now
        for id in Array(incomingBootstrapDeadlines.keys) {
            if let deadline = incomingBootstrapDeadlines[id], deadline <= now {
                incomingBootstrap.removeValue(forKey: id)
                incomingBootstrapDeadlines.removeValue(forKey: id)
            }
        }
    }

    private func refreshNearbyUsers() {
        pruneIncomingBootstrap()
        securePeripheralEndpoint.prune(isBlocked: isConnectionPeerBlocked)
        for id in Array(secureCentralEndpoints.keys) {
            guard let endpoint = secureCentralEndpoints[id] else { continue }
            if endpoint.isExpired || isConnectionPeerBlocked(endpoint.peerID) {
                if let peripheral = discoveredPeripherals[id] { disconnectPeripheral(peripheral) }
            }
        }
        let now = ContinuousClock.now
        if now >= lastSecureRefresh.advanced(by: .seconds(15)), let data = profileData, let peripheralManager {
            lastSecureRefresh = now
            for endpoint in Array(secureCentralEndpoints.values) { endpoint.refreshProfile(data) }
            securePeripheralEndpoint.refreshProfiles(data, manager: peripheralManager)
        }
        connectionPeers.prune()
        connectionAssembler.prune()

        removeStaleUsers()

        for peripheral in discoveredPeripherals.values {

            guard peripheral.state == .connected else {
                continue
            }

            peripheral.readRSSI()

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
              let centralManager,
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

        guard Self.secureDiscoveryEnabled else { disconnectPeripheral(peripheral); return }
        peripheral.discoverCharacteristics([SecureBluetoothCentralEndpoint.uuid, bootstrapUUID], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard isTrackedPeripheral(peripheral), peripheral.state == .connected,
              service.uuid == Configuration.serviceUUID else { return }
        guard error == nil, Self.secureDiscoveryEnabled,
              let secure = service.characteristics?.first(where: { $0.uuid == SecureBluetoothCentralEndpoint.uuid }),
              secure.properties.contains(.write), secure.properties.contains(.notify) else {
            disconnectPeripheral(peripheral); return
        }
        guard let bootstrap = service.characteristics?.first(where: { $0.uuid == bootstrapUUID }),
              bootstrap.properties.contains(.read), bootstrap.properties.contains(.write) else { disconnectPeripheral(peripheral); return }
        secureCharacteristics[peripheral.identifier] = secure
        remoteBootstrapCharacteristics[peripheral.identifier] = bootstrap
        peripheral.readValue(for: bootstrap)
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        guard isTrackedPeripheral(peripheral), secureCharacteristics[peripheral.identifier] === characteristic else { return }
        secureCentralEndpoints[peripheral.identifier]?.didUpdateNotificationState(peripheral, characteristic: characteristic, error: error)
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

        if remoteBootstrapCharacteristics[peripheralID] === characteristic {
            guard error == nil, pendingBootstrap[peripheralID] == nil, secureCentralEndpoints[peripheralID] == nil,
                  let data = characteristic.value, let remote = try? PublicIdentityBootstrap.decode(data),
                  let local = currentProfile?.id, remote.profileID != local, !isConnectionPeerBlocked(remote.profileID),
                  let packet = try? DeviceIdentityService().publicBootstrap(for: local),
                  peripheral.maximumWriteValueLength(for: .withResponse) >= packet.count else { disconnectPeripheral(peripheral); return }
            pendingBootstrap[peripheralID] = remote
            peripheral.writeValue(packet, for: characteristic, type: .withResponse)
            return
        }
        if secureCharacteristics[peripheralID] === characteristic {
            secureCentralEndpoints[peripheralID]?.didUpdateValue(peripheral, characteristic: characteristic, error: error)
            return
        }

        // No legacy profile decoding, even if a stale callback arrives.
        disconnectPeripheral(peripheral)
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
        guard peripheral === peripheralManager, isDiscovering, Self.secureDiscoveryEnabled,
              request.characteristic === bootstrapCharacteristic, let local = currentProfile?.id,
              let data = try? DeviceIdentityService().publicBootstrap(for: local) else {
            peripheral.respond(to: request, withResult: .readNotPermitted); return
        }
        guard request.offset <= data.count else { peripheral.respond(to: request, withResult: .invalidOffset); return }
        request.value = data.subdata(in: request.offset..<data.count)
        peripheral.respond(to: request, withResult: .success)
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

        if let centralManager, centralManager.state == .poweredOn,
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

// MARK: - Connection Transport

extension BluetoothDiscoveryService: ConnectionTransportProtocol {
    var receivedConnectionMessagePublisher: AnyPublisher<ReceivedConnectionMessage, Never> {
        connectionSubject.eraseToAnyPublisher()
    }

    private func connectionTarget(for profileID: UUID) -> (CBPeripheral, CBCharacteristic)? {
        // Signed-only legacy connection transport is intentionally unavailable.
        return nil
    }

    func sendContact(_ contact: ContactExchange, to peer: UUID) throws {
        guard let endpoint = secureConnectionTarget(peer) else { throw ConnectionTransportError.peerUnavailable }
        try endpoint.sendContact(contact)
    }
    
    private func receiveContact(
        _ contact: ContactExchange,
        peer: UUID
    ) {
        guard NetworkingBuildConfiguration.encryptedConnectionsEnabled,
              isDiscovering,
              !isConnectionPeerBlocked(peer) else {
            return
        }

        onContact?(peer, contact)
    }
    
    func canSendChat(to peer: UUID, requestID: UUID) -> Bool {
        isChatAuthorized(peer, requestID) && secureConnectionTarget(peer) != nil
    }

    // Successful return means queued, not delivered.
    func sendChat(_ message: BluetoothChatMessage) throws {
        guard message.isValid, message.senderID == currentProfile?.id,
              isChatAuthorized(message.recipientID, message.requestID) else {
            throw ConnectionTransportError.invalidMessage
        }
        guard let endpoint = secureConnectionTarget(message.recipientID) else {
            throw ConnectionTransportError.peerUnavailable
        }
        try endpoint.sendChat(message)
    }

    private func receiveChat(_ message: BluetoothChatMessage, peer: UUID) {
        guard NetworkingBuildConfiguration.encryptedConnectionsEnabled, isDiscovering,
              message.isValid, message.senderID == peer, message.recipientID == currentProfile?.id,
              !isConnectionPeerBlocked(peer), isChatAuthorized(peer, message.requestID) else { return }
        onChat?(peer, message)
    }

    private func secureConnectionTarget(_ peer: UUID) -> SecureBluetoothCentralEndpoint? {
        guard NetworkingBuildConfiguration.encryptedConnectionsEnabled, isDiscovering, !isConnectionPeerBlocked(peer) else { return nil }
        let candidates = secureCentralEndpoints.values.filter { $0.peerID == peer && !$0.isExpired }
        guard candidates.count == 1, let endpoint = candidates.first, endpoint.canSendConnection else { return nil }
        return endpoint
    }

    func canSendConnectionMessage(to profileID: UUID) -> Bool {
        secureConnectionTarget(profileID) != nil
    }

    func sendConnectionMessage(_ message: ConnectionMessage) async throws {
        try Task.checkCancellation()
        guard message.isValid, message.senderID == currentProfile?.id, !message.isExpired() else {
            throw ConnectionTransportError.invalidMessage
        }
        guard let endpoint = secureConnectionTarget(message.recipientID) else {
            throw ConnectionTransportError.peerUnavailable
        }
        try endpoint.sendConnection(message)
    }

    private func receiveSecureConnection(_ message: ConnectionMessage, peer: UUID) {
        guard NetworkingBuildConfiguration.encryptedConnectionsEnabled, isDiscovering,
              message.senderID == peer, message.recipientID == currentProfile?.id,
              message.isValid, !message.isExpired(), !isConnectionPeerBlocked(peer) else { return }
        connectionSubject.send(ReceivedConnectionMessage(message: message, peerProfileID: peer))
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
        if isTrackedPeripheral(peripheral), remoteBootstrapCharacteristics[id] === characteristic {
            guard error == nil, let remote = pendingBootstrap.removeValue(forKey: id),
                  attachSecureCentral(peripheralID: id, peerID: remote.profileID, bootstrap: remote) else { disconnectPeripheral(peripheral); return }
            return
        }
        if isTrackedPeripheral(peripheral), secureCharacteristics[id] === characteristic {
            secureCentralEndpoints[id]?.didWriteValue(peripheral, characteristic: characteristic, error: error)
            return
        }
        guard isTrackedPeripheral(peripheral), var write = connectionWrites[id],
              write.characteristic === characteristic else { return }
        if isConnectionPeerBlocked(write.recipientID) { abortConnectionWrite(id, token: write.token, error: ConnectionTransportError.cancelled); return }
        if let error { abortConnectionWrite(id, token: write.token, error: error); return }
        write.index += 1
        guard write.index < write.frames.count else { finishConnectionWrite(id); return }
        connectionWrites[id] = write
        peripheral.writeValue(write.frames[write.index], for: characteristic, type: .withResponse)
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didSubscribeTo characteristic: CBCharacteristic) {
        guard peripheral === peripheralManager, Self.secureDiscoveryEnabled, isDiscovering,
              characteristic === securePeripheralEndpoint.characteristic, secureSubscribers.count < 16 else { return }
        secureSubscribers[central.identifier] = central
        pruneIncomingBootstrap()
        incomingBootstrapDeadlines.removeValue(forKey: central.identifier)
        if let remote = incomingBootstrap.removeValue(forKey: central.identifier),
           let link = makeBootstrapLink(remote, transportID: central.identifier, initiator: false) {
            if !securePeripheralEndpoint.bind(central, link: link) { link.close() }
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didUnsubscribeFrom characteristic: CBCharacteristic) {
        guard peripheral === peripheralManager, characteristic === securePeripheralEndpoint.characteristic else { return }
        secureSubscribers.removeValue(forKey: central.identifier)
        incomingBootstrap.removeValue(forKey: central.identifier)
        incomingBootstrapDeadlines.removeValue(forKey: central.identifier)
        securePeripheralEndpoint.unbind(central.identifier)
    }

    func peripheralManagerIsReady(toUpdateSubscribers peripheral: CBPeripheralManager) {
        guard peripheral === peripheralManager, isDiscovering else { return }
        securePeripheralEndpoint.flush(peripheral)
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
        if let first = requests.first, first.characteristic.uuid == bootstrapUUID {
            pruneIncomingBootstrap()
            guard peripheral === peripheralManager, isDiscovering, Self.secureDiscoveryEnabled,
                  requests.count == 1, first.characteristic === bootstrapCharacteristic, first.offset == 0,
                  incomingBootstrap.count < 16, incomingBootstrap[first.central.identifier] == nil,
                  secureSubscribers[first.central.identifier] == nil,
                  let data = first.value, let remote = try? PublicIdentityBootstrap.decode(data),
                  let local = currentProfile?.id, remote.profileID != local, !isConnectionPeerBlocked(remote.profileID) else {
                peripheral.respond(to: first, withResult: .requestNotSupported); return
            }
            incomingBootstrap[first.central.identifier] = remote
            incomingBootstrapDeadlines[first.central.identifier] = ContinuousClock.now.advanced(by: .seconds(30))
            peripheral.respond(to: first, withResult: .success)
            return
        }
        if let first = requests.first, first.characteristic.uuid == SecureBluetoothPeripheralEndpoint.uuid {
            guard peripheral === peripheralManager, Self.secureDiscoveryEnabled, isDiscovering,
                  first.characteristic === securePeripheralEndpoint.characteristic else {
                peripheral.respond(to: first, withResult: .requestNotSupported); return
            }
            securePeripheralEndpoint.receive(requests, manager: peripheral, localProfileData: { [weak self] in self?.profileData }, onConnection: { [weak self] peer, message in
                self?.receiveSecureConnection(message, peer: peer)
            }, onContact: { [weak self] peer, contact in
                self?.receiveContact(contact, peer: peer)
            }, onChat: { [weak self] peer, message in
                self?.receiveChat(message, peer: peer)
            }) { _, _ in
                // Only central-side authenticated profiles enter nearby discovery.
            }
            return
        }

        if let first = requests.first {
            peripheral.respond(to: first, withResult: .writeNotPermitted)
        }
    }
}
