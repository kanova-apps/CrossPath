//
//  DiscoveryViewModel.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation
import Combine
import CoreBluetooth
import UserNotifications

@MainActor
final class DiscoveryViewModel: ObservableObject {

    @Published private(set) var chatRevision = 0
    @Published private(set) var chatError: String?
    private var chatService: BluetoothChatService?
    private var chatIdentity: UUID?

    private func chatAuthorized(_ peer: UUID, _ request: UUID) -> Bool {
        isApplicationActive && NetworkingBuildConfiguration.encryptedConnectionsEnabled &&
        contactConnection(peer)?.requestID == request
    }
    private func configureChat() {
        guard !personalDataResetInProgress, connectionsEnabled, profile.isValid,
              connectionIdentity == profile.id,
              let bluetooth = discoveryService as? BluetoothDiscoveryService else { return }
        if chatIdentity != profile.id {
            chatService?.stop(); chatService = nil; chatIdentity = nil; activeChatRequest = nil
        }
        if chatService == nil {
            do {
                let store = try BluetoothChatStore(localProfileID: profile.id)
                chatService = BluetoothChatService(localID: profile.id, store: store,
                    connections: { [weak self] in self?.connectionSnapshot.connected ?? [] },
                    authorized: { [weak self] peer, request in self?.chatAuthorized(peer, request) ?? false },
                    ready: { [weak self] peer, request in
                        guard let self else { return false }
                        return self.isBluetoothChatReady(peer: peer, request: request) || self.isWiFiChatReady(peer: peer, request: request)
                    },
                    send: { [weak self, weak bluetooth] message in
                        guard let self else { throw ConnectionTransportError.peerUnavailable }
                        if self.isBluetoothChatReady(peer: message.recipientID, request: message.requestID), let bluetooth {
                            do { try bluetooth.sendChat(message); return } catch { }
                        }
                        try self.wifiChatProvider.sendChat(message)
                    }, changed: { [weak self] in self?.chatRevision += 1 },
                    report: { [weak self] error in self?.chatError = error.localizedDescription },
                    incoming: { [weak self] message in
                        guard let self else { return }
                        if self.activeChatRequest == message.requestID {
                            self.markChatRead(peer: message.senderID, request: message.requestID)
                        } else {
                            self.smartNotifications.notify(.chat, localID: self.profile.id, subjectID: message.id)
                        }
                    })
                chatIdentity = profile.id
                chatError = nil
            } catch { chatError = error.localizedDescription }
        }
        if isApplicationActive { chatService?.start() }
    }
    private var activeChatRequest: UUID?
    var unreadChatCount: Int {
        connectionSnapshot.connected.reduce(0) { $0 + unreadChatCount(peer: $1.remoteProfileID, request: $1.requestID) }
    }
    func unreadChatCount(peer: UUID, request: UUID) -> Int {
        guard chatIdentity == profile.id else { return 0 }
        return chatService?.unreadCount(peer: peer, request: request) ?? 0
    }
    func markChatRead(peer: UUID, request: UUID) {
        guard chatIdentity == profile.id else { return }
        do { try chatService?.markRead(peer: peer, request: request) }
        catch { chatError = error.localizedDescription }
    }
    func openChat(peer: UUID, request: UUID) {
        activeChatRequest = request
        markChatRead(peer: peer, request: request)
    }
    func closeChat(request: UUID) {
        if activeChatRequest == request { activeChatRequest = nil }
    }
    func chatEntries(peer: UUID, request: UUID) -> [BluetoothChatEntry] {
        guard chatIdentity == profile.id else { return [] }
        return chatService?.entries(peer: peer, request: request) ?? []
    }
    func deleteChat(peer: UUID, request: UUID) throws {
        guard chatIdentity == profile.id, let chatService else { throw ConnectionTransportError.peerUnavailable }
        try chatService.deleteConversation(peer: peer, request: request)
    }
    func isBluetoothChatReady(peer: UUID, request: UUID) -> Bool {
        bluetoothDiscoveryEnabled && bluetoothState == .poweredOn && isDiscovering &&
        chatAuthorized(peer, request) &&
        (discoveryService as? BluetoothDiscoveryService)?.canSendChat(to: peer, requestID: request) == true
    }
    func isWiFiChatReady(peer: UUID, request: UUID) -> Bool {
        wifiDiscoveryEnabled && isDiscovering && chatAuthorized(peer, request) && wifiChatProvider.canSendChat(to: peer, request: request)
    }
    func sendChatText(_ text: String, peer: UUID, request: UUID) throws {
        guard chatIdentity == profile.id, let chatService else { throw ConnectionTransportError.peerUnavailable }
        try chatService.enqueue(text, peer: peer, request: request)
    }
    func retryChat(_ id: UUID, peer: UUID, request: UUID) throws {
        guard chatIdentity == profile.id, let chatService else { throw ConnectionTransportError.peerUnavailable }
        try chatService.retry(id, peer: peer, request: request)
    }

    @Published private(set) var contactRevision = 0
    func contactCard(for peer: UUID? = nil) -> ContactCard {
        guard !personalDataResetInProgress, peer.map({ !blockedProfileService.isBlocked($0) }) ?? true else { return ContactCard() }
        return (try? ContactCardStore(localID: profile.id).load(peer: peer)) ?? ContactCard()
    }
    func saveContactCard(_ card: ContactCard) throws {
        guard !personalDataResetInProgress, profile.isValid, card.isValid else { throw CocoaError(.coderInvalidValue) }
        try ContactCardStore(localID: profile.id).save(card)
        contactRevision += 1
    }
    private func contactConnection(_ peer: UUID) -> Connection? {
        guard !personalDataResetInProgress, !privacyHidden, !blockedProfileService.isBlocked(peer), connectionIdentity == profile.id else { return nil }
        return connectionSnapshot.connected.first { $0.remoteProfileID == peer && $0.localProfileID == profile.id }
    }
    func shareContact(_ card: ContactCard, with peer: UUID) throws {
        guard let connection = contactConnection(peer), let bluetooth = discoveryService as? BluetoothDiscoveryService else { throw ConnectionTransportError.peerUnavailable }
        let own = contactCard()
        guard card.isValid, !card.isEmpty,
              card.email.isEmpty || card.email == own.email,
              card.phone.isEmpty || card.phone == own.phone,
              card.linkedIn.isEmpty || card.linkedIn == own.linkedIn,
              card.whatsApp.isEmpty || card.whatsApp == own.whatsApp else { throw CocoaError(.coderInvalidValue) }
        let exchange = ContactExchange(requestID: connection.requestID, card: card)
        _ = try exchange.encode()
        try bluetooth.sendContact(exchange, to: peer)
    }
    private func receiveContact(_ exchange: ContactExchange, from peer: UUID) {
        guard let connection = contactConnection(peer), connection.requestID == exchange.requestID,
              exchange.card.isValid, !exchange.card.isEmpty else { return }
        do {
            try ContactCardStore(localID: profile.id).save(exchange.card, peer: peer)
            contactRevision += 1
        } catch { errorMessage = "Unable to save received contact details." }
    }
    func forgetContact(_ peer: UUID) {
        do {
            try ContactCardStore(localID: profile.id).delete(peer: peer)
            contactRevision += 1
        } catch { errorMessage = "Unable to delete saved contact details. Please try again." }
    }

    @Published private(set) var personalDataResetInProgress = false

    @Published private(set) var personalDataResetCompleted = false

    func exportPersonalData() throws -> Data {
        guard !personalDataResetInProgress else { throw CocoaError(.userCancelled) }
        stopDiscovery()
        connectionService?.stop()
        return try PersonalDataService().exportData()
    }

    func deletePersonalData() throws {
        guard !personalDataResetCompleted else { return }
        let service = try PersonalDataService()
        service.beginReset()
        personalDataResetInProgress = true
        chatService?.stop(); chatService = nil; chatIdentity = nil; activeChatRequest = nil
        cancellables.removeAll()
        sessionService.onSessionExpired = nil
        stopDiscovery()
        connectionService?.stop()
        connectionSubscription?.cancel()
        connectionSubscription = nil
        connectionService = nil
        connectionIdentity = nil
        connectionSnapshot = .empty
        eventExpiryTask?.cancel(); eventExpiryTask = nil
        activeEvent = nil; eventObjectives = []; eventOwner = nil; eventJoinedAt = nil
        eventSeen.removeAll(); eventStrong.removeAll()
        networkingActivity.reset(profile.id)
        clearEncounters()
        clearFavourites()
        for blocked in blockedProfileService.blockedProfiles { _ = blockedProfileService.unblock(blocked.id) }
        smartNotifications.suspendForReset()
        profileStore.delete()
        profile = UserProfile()
        eventHistory = []
        verifiedOnlySharing = true
        privacyHidden = true
        privacyAnalytics = false
        profileSharingPolicy = ProfileSharingPolicy(hiddenFields: [])
        try service.deleteStoredData { try DeviceIdentityService().deleteAllIdentities() }
        personalDataResetCompleted = true
    }

    @Published private(set) var verifiedOnlySharing = UserDefaults.standard.bool(forKey: "crosspath.privacy.verifiedOnly")

    func setVerifiedOnlySharing(_ enabled: Bool) {
        stopDiscovery()
        verifiedOnlySharing = enabled
        UserDefaults.standard.set(enabled, forKey: "crosspath.privacy.verifiedOnly")
    }

    @Published private(set) var privacyHidden = UserDefaults.standard.bool(forKey: "crosspath.privacy.hidden")
    @Published private(set) var privacyAnalytics = !UserDefaults.standard.bool(forKey: "crosspath.privacy.analyticsDisabled")

    @Published private(set) var profileSharingPolicy = ProfileSharingPolicy(
        hiddenFields: Set((UserDefaults.standard.stringArray(forKey: "crosspath.privacy.hiddenFields") ?? [])
            .compactMap(ProfileSharingField.init(rawValue:)))
    )

    func setProfileSharing(_ field: ProfileSharingField, visible: Bool) {
        // Close existing sessions before changing the data they may transmit.
        stopDiscovery()
        if visible { profileSharingPolicy.hiddenFields.remove(field) }
        else { profileSharingPolicy.hiddenFields.insert(field) }
        UserDefaults.standard.set(profileSharingPolicy.hiddenFields.map(\.rawValue).sorted(),
                                  forKey: "crosspath.privacy.hiddenFields")
        discoveryCoordinator.updateProfile(discoveryProfile)
    }

    func setPrivacyHidden(_ hidden: Bool) {
        privacyHidden = hidden
        UserDefaults.standard.set(hidden, forKey: "crosspath.privacy.hidden")
        if hidden { stopDiscovery() }
    }
    func setPrivacyAnalytics(_ enabled: Bool) {
        privacyAnalytics = enabled
        UserDefaults.standard.set(!enabled, forKey: "crosspath.privacy.analyticsDisabled")
    }
    func clearPrivacyActivity() {
        stopDiscovery()
        endEvent()
        clearEncounters()
        networkingActivity.reset(profile.id)
        clearEventHistory()
    }

    let networkingActivity = NetworkingActivityStore()

    @Published private(set) var activeEvent: NetworkingEvent?
    @Published private(set) var eventHistory: [EventSummary] = []
    @Published private(set) var eventObjectives: [NetworkingGoal] = []
    private var eventSeen: Set<UUID> = []
    private var eventStrong: Set<UUID> = []
    private var eventJoinedAt: Date?
    private var eventExpiryTask: Task<Void, Never>?
    private var eventOwner: UUID?
    private var eventHistoryKey: String { "crosspath.event.history.\(profile.id.uuidString)" }

    func loadEventHistory() {
        eventHistory = (UserDefaults.standard.data(forKey: eventHistoryKey)
            .flatMap { try? JSONDecoder().decode([EventSummary].self, from: $0) }) ?? []
    }

    private var discoveryProfile: UserProfile {
        var copy = profile
        copy.eventPresence = activeEvent.flatMap { $0.isValid() ? $0.presence : nil }
        if copy.eventPresence != nil, !eventObjectives.isEmpty { copy.networkingGoals = eventObjectives }
        return profileSharingPolicy.applying(to: copy)
    }

    func joinEvent(_ event: NetworkingEvent, objectives: [NetworkingGoal]) throws {
        guard activeEvent == nil else { throw EventModeError.alreadyActive }
        guard event.isValid() else { throw EventModeError.invalidInvitation }
        var candidate = profile
        candidate.eventPresence = event.presence
        let goals = NetworkingSelectionPolicy.normalizeGoals(objectives)
        if !goals.isEmpty { candidate.networkingGoals = goals }
        guard discoveryService.validateProfile(profileSharingPolicy.applying(to: candidate)) == nil else { throw EventModeError.profileTooLarge }
        loadEventHistory()
        eventOwner = profile.id
        eventJoinedAt = .now
        eventSeen.removeAll(); eventStrong.removeAll()
        eventObjectives = goals
        activeEvent = event
        discoveryCoordinator.updateProfile(discoveryProfile)
        clearIntelligentMatching()
        updateMatches(discoveryCoordinator.nearbyUsers)
        eventExpiryTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(max(0, event.endsAt.timeIntervalSinceNow)))
            guard !Task.isCancelled else { return }
            self?.validateEvent()
        }
    }

    func validateEvent() {
        if let event = activeEvent, event.endsAt <= .now || eventOwner != profile.id { endEvent() }
    }

    func endEvent() {
        guard let event = activeEvent else { return }
        eventExpiryTask?.cancel(); eventExpiryTask = nil
        let joined = eventJoinedAt ?? event.startsAt
        let end = min(Date.now, event.endsAt)
        let count = connectionSnapshot.connected.filter {
            eventSeen.contains($0.remoteProfileID) && $0.connectedAt >= joined && $0.connectedAt <= end
        }.count
        if eventOwner == profile.id {
            eventHistory.insert(.init(event: event, endedAt: end, discoveredCount: eventSeen.count,
                strongMatchCount: eventStrong.count, localConnectionCount: count), at: 0)
            eventHistory = Array(eventHistory.prefix(50))
            if let data = try? JSONEncoder().encode(eventHistory) { UserDefaults.standard.set(data, forKey: eventHistoryKey) }
        }
        activeEvent = nil; eventObjectives = []; eventOwner = nil; eventJoinedAt = nil
        eventSeen.removeAll(); eventStrong.removeAll()
        discoveryCoordinator.updateProfile(discoveryProfile)
        clearIntelligentMatching()
        updateMatches(discoveryCoordinator.nearbyUsers)
    }

    func clearEventHistory() {
        eventHistory = []
        UserDefaults.standard.removeObject(forKey: eventHistoryKey)
    }

    let smartNotifications = SmartNotificationService()

    // MARK: - Published State

    @Published var profile: UserProfile

    @Published private(set) var nearbyUsers: [NearbyUser] = []

    @Published private(set) var isDiscovering = false

    @Published private(set) var bluetoothState: CBManagerState = .unknown

    @Published private(set) var errorMessage: String?

    @Published private(set) var filter = DiscoveryFilter()
    
    
    @Published var selectedDuration: DiscoveryDuration = .thirtyMinutes

    @Published private(set) var discoverySession: DiscoverySession?

    @Published private(set) var isStartingDiscovery = false
    
    @Published private(set) var encounters: [Encounter] = []
    
    @Published private(set) var favourites: [FavouriteProfile] = []
    
    @Published private(set) var blockedProfiles: [BlockedProfile] = []
    
    @Published private(set) var filteredUsers: [NearbyUser] = []
    
    
    @Published private(set) var intelligentMatches: [UUID: IntelligentMatchResult] = [:]

    @Published private(set) var nearbyOpportunities: [ConnectionOpportunity] = []

    @Published private(set) var isIntelligentMatching = false

    @Published private(set) var connectionSnapshot: ConnectionManagementSnapshot = .empty
    @Published private(set) var connectionSetupError: String?
    private var connectionService: ConnectionRequestService?
    private var connectionIdentity: UUID?
    private var connectionSubscription: AnyCancellable?

    var connectionsEnabled: Bool {
        NetworkingBuildConfiguration.encryptedConnectionsEnabled &&
            discoveryService is any ConnectionTransportProtocol
    }

    func prepareBluetoothForMainScreen() {
        guard !personalDataResetInProgress, LegalAcceptanceStore().isAccepted else { return }
        guard !NetworkingBuildConfiguration.cloudNetworkingEnabled else { return }
        (discoveryService as? BluetoothDiscoveryService)?.prepareBluetooth()
    }

    func configureConnections() {
        guard !personalDataResetInProgress, LegalAcceptanceStore().isAccepted else { return }
        guard connectionsEnabled, profile.isValid,
              let transport = discoveryService as? any ConnectionTransportProtocol else { return }
        if connectionIdentity != profile.id {
            connectionService?.stop()
            connectionSubscription?.cancel()
            connectionService = nil
            connectionIdentity = nil
            connectionSnapshot = .empty
        }
        if connectionService == nil {
            do {
                let store = try ConnectionPersistenceStore(localProfileID: profile.id)
                let service = ConnectionRequestService(persistence: store, transport: LocalConnectionTransport(bluetooth: transport, wifi: wifiChatProvider),
                    isBlocked: { [weak self] id in self?.isBlocked(id) ?? true },
                    resolveProfile: { [weak self] id in
                        self?.wifiChatProvider.nearbyUsers.first { $0.profile.id == id }?.profile ?? self?.nearbyUsers.first { $0.profile.id == id }?.profile
                    })
                connectionService = service
                connectionIdentity = profile.id
                connectionSubscription = service.managementSnapshotPublisher.sink { [weak self] snapshot in
                    guard let self else { return }
                    let previous = Set(self.connectionSnapshot.incoming.map(\.id))
                    self.connectionSnapshot = snapshot
                    guard self.isApplicationActive else { return }
                    for request in snapshot.incoming where !previous.contains(request.id) && !self.isBlocked(request.remoteProfile.id) {
                        self.smartNotifications.notify(.request, localID: self.profile.id, subjectID: request.id)
                    }
                }
                connectionSetupError = nil
            } catch {
                connectionSetupError = error.localizedDescription
            }
        }
        if isApplicationActive { connectionService?.start() }
        configureChat()
    }

    func connectionRelationship(for id: UUID) -> ConnectionRelationship {
        guard connectionIdentity == profile.id else { return .unavailable }
        return connectionService?.relationship(with: id) ?? .unavailable
    }

    func connect(to remote: UserProfile) {
        performConnectionAction { _ = try $0.sendRequest(to: remote) }
    }

    func performConnectionAction(_ action: (ConnectionRequestService) throws -> Void) {
        guard connectionIdentity == profile.id, let service = connectionService else {
            errorMessage = connectionSetupError ?? "Connection service unavailable."
            return
        }
        do { try action(service) } catch { errorMessage = error.localizedDescription }
    }

    // MARK: - Dependencies

    @Published var gpsDiscoveryEnabled = false
    @Published private(set) var discoveryPaused = false
    @Published private(set) var bluetoothDiscoveryEnabled = false
    @Published private(set) var bluetoothEnablePending = false
    @Published private(set) var bluetoothSettingsNotice: String?
    private var bluetoothNoticeRequested = false
    private var bluetoothPreferred = true
    private var persistDiscoveryPreferences = false
    private var startAfterBluetoothCheck = false
    private var bluetoothCheckTask: Task<Void, Never>?
    @Published var wifiDiscoveryEnabled = false {
        didSet { if persistDiscoveryPreferences { UserDefaults.standard.set(wifiDiscoveryEnabled, forKey: "discovery.wifiPreferred") } }
    }

    func setBluetoothDiscoveryEnabled(_ enabled: Bool) {
        bluetoothPreferred = enabled
        if persistDiscoveryPreferences { UserDefaults.standard.set(enabled, forKey: "discovery.bluetoothPreferred") }
        bluetoothSettingsNotice = nil
        bluetoothNoticeRequested = enabled
        if !enabled {
            bluetoothEnablePending = false
            bluetoothDiscoveryEnabled = false
            return
        }
        checkBluetoothAvailability()
    }

    func preparePreferredBluetooth() {
        if bluetoothPreferred && bluetoothState == .unknown && !bluetoothEnablePending {
            checkBluetoothAvailability()
        }
    }

    func clearBluetoothSettingsNotice() { bluetoothSettingsNotice = nil }

    private func checkBluetoothAvailability() {
        bluetoothEnablePending = true
        (discoveryService as? BluetoothDiscoveryService)?.prepareBluetooth()
        if bluetoothState != .unknown && bluetoothState != .resetting {
            applyBluetoothState(bluetoothState)
        }
    }

    private func applyBluetoothState(_ state: CBManagerState) {
        bluetoothState = state
        bluetoothDiscoveryEnabled = bluetoothPreferred && state == .poweredOn
        guard state != .unknown && state != .resetting else { return }
        if bluetoothEnablePending {
            bluetoothEnablePending = false
            let shouldShowNotice = bluetoothNoticeRequested
            bluetoothNoticeRequested = false
            if shouldShowNotice {
            switch state {
            case .poweredOff: bluetoothSettingsNotice = "Turn on Bluetooth in Settings → Bluetooth, then try again."
            case .unauthorized: bluetoothSettingsNotice = "Allow Bluetooth access in CrossPath settings, then try again."
            case .unsupported: bluetoothSettingsNotice = "Bluetooth discovery is not supported on this device."
            default: break
            }
            }
        }
        if startAfterBluetoothCheck {
            startAfterBluetoothCheck = false
            bluetoothCheckTask?.cancel()
            isStartingDiscovery = false
            startDiscovery()
        }
    }
    private let wifiChatProvider: LocalNetworkDiscoveryProvider
    private let discoveryCoordinator: DiscoveryCoordinator
    private let discoveryService: any BluetoothDiscoveryProtocol

    private let profileStore: ProfileStore
    
    private let filterService = DiscoveryFilterService()
    
    private let profileCompletionService = ProfileCompletionService()
    
    private let sessionService: DiscoverySessionService
    
    private let encounterService: EncounterService
    
    private let favouriteService: FavouriteService
    
    private let blockedProfileService: BlockedProfileService
    
    private let profileDeduplicationService = ProfileDeduplicationService()

    private let matchCacheService: MatchCacheService
    
    private var availabilityStatuses: [UUID: AvailabilityStatus] = [:]
    
    private let intelligentMatchingCoordinator: any IntelligentMatchingCoordinatorProtocol

    private let opportunityDiscoveryService = OpportunityDiscoveryService()
    
    private var cancellables = Set<AnyCancellable>()

    
    private var isApplicationActive = true
    
    private var lastMatchingRequestSignature: MatchingRequestSignature?
    
    // MARK: - Initialization

    init(
        discoveryService: (any BluetoothDiscoveryProtocol)? = nil,
        profileStore: ProfileStore? = nil,
        matchingService: MatchingService = .init(),
        sessionService: DiscoverySessionService? = nil,
        encounterService: EncounterService? = nil,
        favouriteService: FavouriteService? = nil,
        blockedProfileService: BlockedProfileService? = nil,
        intelligentMatchingCoordinator:(any IntelligentMatchingCoordinatorProtocol)? = nil
    ) {

        let bluetoothService = discoveryService ?? BluetoothDiscoveryService()
        self.discoveryService = bluetoothService
        let blocked = blockedProfileService ?? BlockedProfileService()
        let wifi = LocalNetworkDiscoveryProvider(allowFirstContact: true, allowed: { id in !blocked.isBlocked(id) })
        self.wifiChatProvider = wifi
        self.discoveryCoordinator = DiscoveryCoordinator(providers: [BluetoothDiscoveryProvider(service: bluetoothService), wifi])

        self.profileStore = profileStore ?? ProfileStore()

        self.sessionService =  sessionService ?? DiscoverySessionService()

        self.encounterService =  encounterService ?? EncounterService()

        self.favouriteService = favouriteService ?? FavouriteService()

        self.blockedProfileService = blocked

        self.intelligentMatchingCoordinator =  intelligentMatchingCoordinator ??  IntelligentMatchingCoordinator()

        self.matchCacheService = MatchCacheService(  matchingService: matchingService)

        self.profile = self.profileStore.load()
        if discoveryService == nil {
            bluetoothPreferred = UserDefaults.standard.object(forKey: "discovery.bluetoothPreferred") as? Bool ?? true
            wifiDiscoveryEnabled = UserDefaults.standard.object(forKey: "discovery.wifiPreferred") as? Bool ?? true
            persistDiscoveryPreferences = true
        }

        wifi.chatAuthorized = { [weak self] peer, request in self?.chatAuthorized(peer, request) ?? false }
        wifi.onChat = { [weak self] peer, message in self?.chatService?.receive(message, peer: peer) }
        if let bluetooth = self.discoveryService as? BluetoothDiscoveryService {
            bluetooth.isChatAuthorized = { [weak self] peer, request in self?.chatAuthorized(peer, request) ?? false }
            bluetooth.onChat = { [weak self] peer, message in self?.chatService?.receive(message, peer: peer) }
            bluetooth.onContact = { [weak self] peer, exchange in self?.receiveContact(exchange, from: peer) }
            bluetooth.isConnectionPeerBlocked = { [weak self] id in
                self?.blockedProfileService.isBlocked(id) ?? true
            }
        }

        if PersonalDataService.resetPending() {
            personalDataResetInProgress = true
            return
        }
        bind()

        configureSessionService()

        cleanUpBlockedProfiles()
        configureConnections()
    }
    

    // MARK: - Computed Properties

    var bluetoothStatus: String {
        switch bluetoothState {
        case .poweredOn: "Bluetooth ready"
        case .poweredOff: "Bluetooth disabled"
        case .unauthorized: "Permission required"
        case .unsupported: "Unsupported device"
        case .resetting: "Resetting Bluetooth"
        case .unknown: "Bluetooth not initialized"
        @unknown default: "Unavailable"
        }
    }
    
    var activeFilterCount: Int {
        filter.activeFilterCount
    }

    var hasActiveFilters: Bool {
        filter.isActive
    }

    var totalNearbyCount: Int {
        nearbyUsers.count
    }
    
    // MARK: - Encounter Statistics

    var totalEncounteredPeople: Int {
        encounters.count
    }

    var todayEncounterCount: Int {
        encounters.filter(\.isToday).count
    }

    var strongEncounterCount: Int {
        encounters.filter {
            $0.matchScore >= 75
        }.count
    }
    
    // MARK: - Profile Completion

    var profileCompletion: ProfileCompletionResult {
        profileCompletionService.evaluate(profile)
    }
    
    // MARK: - Session Configuration

    private func configureSessionService() {

        sessionService.$session
            .assign(to: &$discoverySession)

        sessionService.onSessionExpired = { [weak self] in
            self?.stopDiscovery()
        }
    }
    

    // MARK: - Discovery Actions

    func toggleDiscovery() {
        if isDiscovering || isStartingDiscovery || discoveryPaused || startAfterBluetoothCheck {
            stopDiscovery()
        } else {
            startDiscovery()
        }
    }

    func startDiscovery() {
        guard !personalDataResetInProgress, isApplicationActive else { return }
        guard LegalAcceptanceStore().isAccepted else {
            errorMessage = "Please accept the Terms of Use before starting discovery."
            return
        }
        guard !privacyHidden else { errorMessage = "Profile is hidden. Enable discovery in Privacy & Security."; return }
        validateEvent()
        guard !isDiscovering,
              !isStartingDiscovery else {
            return
        }

        guard profile.isValid else {
            errorMessage = "Please create your profile first."
            return
        }

        if bluetoothPreferred && bluetoothState == .unknown && !startAfterBluetoothCheck {
            startAfterBluetoothCheck = true
            isStartingDiscovery = true
            checkBluetoothAvailability()
            bluetoothCheckTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(5))
                guard !Task.isCancelled, let self, self.startAfterBluetoothCheck else { return }
                self.startAfterBluetoothCheck = false
                self.bluetoothEnablePending = false
                self.bluetoothNoticeRequested = false
                self.isStartingDiscovery = false
                self.startDiscoveryWithoutBluetoothWait()
            }
            return
        }
        beginAvailableDiscovery()
    }

    private func startDiscoveryWithoutBluetoothWait() {
        guard isApplicationActive, !personalDataResetInProgress, !privacyHidden, LegalAcceptanceStore().isAccepted, profile.isValid else { return }
        beginAvailableDiscovery()
    }

    private func beginAvailableDiscovery() {
        var sources = Set<DiscoverySource>()
        if bluetoothDiscoveryEnabled && bluetoothState == .poweredOn { sources.insert(.bluetooth) }
        if NetworkingBuildConfiguration.cloudNetworkingEnabled && wifiDiscoveryEnabled { sources.insert(.localNetwork) }
        let gps = NetworkingBuildConfiguration.cloudNetworkingEnabled && gpsDiscoveryEnabled
        guard !sources.isEmpty || gps else {
            errorMessage = NetworkingBuildConfiguration.cloudNetworkingEnabled
                ? "Enable Bluetooth, Wi-Fi or location discovery."
                : "Turn on Bluetooth to discover nearby people."
            return
        }

        guard saveProfile() else {
            return
        }

        isStartingDiscovery = true
        if gps {
            isDiscovering = true
            isStartingDiscovery = false
            if discoverySession == nil { sessionService.start(duration: selectedDuration) }
        }
        if !sources.isEmpty { discoveryCoordinator.startDiscovery(profile: discoveryProfile, sources: sources) }
    }

    func stopDiscovery() {
        startAfterBluetoothCheck = false
        bluetoothCheckTask?.cancel()
        discoveryPaused = false

        isStartingDiscovery = false

        isDiscovering = false

        sessionService.stop()

        discoveryCoordinator.stopDiscovery()

        clearIntelligentMatching()

        nearbyUsers.removeAll()

        filteredUsers.removeAll()

        matchCacheService.clear()

        availabilityStatuses.removeAll()

        encounterService.flush()

        favouriteService.flush()
    }

    func validateDiscoverySession() {
        sessionService.validateSession()
    }
    
    // MARK: - Discovery Filters

    func applyFilter(_ filter: DiscoveryFilter) {

        guard self.filter != filter else {
            return
        }

        self.filter = filter

        refreshFilteredUsers()
    }

    func resetFilters() {

        applyFilter(.default)
    }

    private func refreshFilteredUsers() {

        let updatedUsers = filterService.apply(
            filter,
            to: nearbyUsers,
            currentProfile: profile
        )

        guard filteredUsers != updatedUsers else {
            return
        }

        filteredUsers = updatedUsers
    }

    // MARK: - Profile Persistence

    @discardableResult
    func saveProfile() -> Bool {
        guard !personalDataResetInProgress else { return false }
        guard ContentModerationService.allowsProfile(profile) else {
            errorMessage = ContentModerationError.objectionableContent.localizedDescription
            return false
        }
        validateEvent()

        if let message = discoveryService.validateProfile(discoveryProfile) {

            errorMessage = message

            return false
        }

        guard profileStore.save(profile) else {

            errorMessage = "Unable to save your profile. Please try again."

            return false
        }

        configureConnections()
        discoveryCoordinator.updateProfile(discoveryProfile)

        updateMatches(discoveryCoordinator.nearbyUsers)

        return true
    }

    // MARK: - Availability

    @discardableResult
    func updateAvailability(_ availability: UserAvailability) -> Bool {

        let previousAvailability = profile.availability

        profile.availability = availability

        guard saveProfile() else {

            profile.availability = previousAvailability

            return false
        }

        return true
    }

    // MARK: - Matching

    func matchResult(
        for user: NearbyUser
    ) -> MatchResult {

        matchCacheService.match(
            currentUser: discoveryProfile,
            nearbyUser: user.profile
        )
    }

    func commonInterests(
        with user: NearbyUser
    ) -> [String] {

        matchResult(for: user).sharedInterests
    }

    // MARK: - Error Handling

    func dismissError() {
        errorMessage = nil
    }

    // MARK: - Binding
    
    private func bind() {

        // MARK: - Nearby Users

        discoveryCoordinator.nearbyUsersPublisher
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in

                guard let self else {
                    return
                }

                self.updateMatches(
                    self.discoveryCoordinator.nearbyUsers
                )
            }
            .store(in: &cancellables)

        // MARK: - Local Profile

        $profile
            .removeDuplicates()
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in

                guard let self,
                      self.discoveryCoordinator.isDiscovering else {

                    return
                }

                self.updateMatches(
                    self.discoveryCoordinator.nearbyUsers
                )
            }
            .store(in: &cancellables)

        // MARK: - Discovery State

        discoveryCoordinator.isDiscoveringPublisher
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isActive in

                self?.handleDiscoveryState(isActive)
            }
            .store(in: &cancellables)

        // MARK: - Bluetooth State

        discoveryService.bluetoothStatePublisher
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in self?.applyBluetoothState(state) }
            .store(in: &cancellables)

        // MARK: - Error Handling

        discoveryCoordinator.errorMessagePublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] message in

                guard let self,
                      let message else {

                    return
                }

                if !(NetworkingBuildConfiguration.cloudNetworkingEnabled && self.gpsDiscoveryEnabled && self.isDiscovering) {
                    self.stopDiscovery()
                }
                self.errorMessage = message
            }
            .store(in: &cancellables)

        // MARK: - Blocked Profiles

        blockedProfileService.$blockedProfiles
            .removeDuplicates()
            .assign(to: &$blockedProfiles)

        // MARK: - Encounters

        encounterService.$encounters
            .map { [weak self] encounters in

                guard let self else {
                    return []
                }

                return encounters.filter {
                    !self.isBlocked($0.id)
                }
            }
            .removeDuplicates()
            .assign(to: &$encounters)

        // MARK: - Favourites

        favouriteService.$favourites
            .map { [weak self] favourites in

                guard let self else {
                    return []
                }

                return favourites.filter {
                    !self.isBlocked($0.id)
                }
            }
            .removeDuplicates()
            .assign(to: &$favourites)
    }

    // MARK: - Discovery State

    private func handleDiscoveryState(
        _ isActive: Bool
    ) {

        guard isApplicationActive, !discoveryPaused, isActive == discoveryCoordinator.isDiscovering else { return }
        if !isActive && NetworkingBuildConfiguration.cloudNetworkingEnabled && gpsDiscoveryEnabled && isDiscovering { return }
        let wasDiscovering = isDiscovering

        isDiscovering = isActive

        if isActive {

            guard isStartingDiscovery ||
                  wasDiscovering else {

                stopDiscovery()

                return
            }

            isStartingDiscovery = false

            if discoverySession == nil {

                sessionService.start(
                    duration: selectedDuration
                )
            }

            updateMatches(
                discoveryCoordinator.nearbyUsers
            )

        } else if wasDiscovering {

            stopDiscovery()
        }
    }
    
    // MARK: - Matching

    private func updateMatches(
        _ users: [NearbyUser]
    ) {

        guard discoveryCoordinator.isDiscovering else {

            let hadMatchingState =
                lastMatchingRequestSignature != nil ||
                intelligentMatchingCoordinator.isMatching ||
                !intelligentMatches.isEmpty ||
                !nearbyOpportunities.isEmpty ||
                isIntelligentMatching

            if !nearbyUsers.isEmpty {

                nearbyUsers.removeAll()
            }

            if !filteredUsers.isEmpty {

                filteredUsers.removeAll()
            }

            if matchCacheService.count > 0 {

                matchCacheService.clear()
            }

            if hadMatchingState {

                clearIntelligentMatching()
            }

            return
        }

        // MARK: - Filter Profiles

        let allowedUsers = blockedProfileService
            .filter(users)
            .filter { user in
                user.profile.id != profile.id && (activeEvent.map { event in user.profile.eventPresence?.matches(event) == true } ?? true)
            }

        // MARK: - Deduplicate Profiles

        let uniqueUsers = profileDeduplicationService
            .deduplicate(allowedUsers)

        // MARK: - Maintain Cache

        let activeProfileIDs = Set(
            uniqueUsers.map { $0.profile.id }
        )

        matchCacheService.retainProfiles(
            activeProfileIDs
        )

        retainValidIntelligentMatches(
            for: uniqueUsers
        )

        // MARK: - Calculate Matches

        let updatedUsers = uniqueUsers.map { user in

            var updatedUser = user

            if let result =
                intelligentMatches[user.profile.id] {

                updatedUser.matchScore = result.score

            } else {

                let result = matchCacheService.match(
                    currentUser: discoveryProfile,
                    nearbyUser: user.profile
                )

                updatedUser.matchScore = result.score
            }

            return updatedUser
        }

        // MARK: - Publish Results

        publishMatchedUsers(updatedUsers)

        // MARK: - Intelligent Matching

        refreshIntelligentMatching()
    }

    // MARK: - Encounter Actions
    
    func removeEncounter(_ encounter: Encounter) {
        encounterService.remove(encounter)
    }

    func clearEncounters() {
        encounterService.clear()
    }

    func refreshEncounters() {
        encounterService.removeExpiredEncounters()
    }

    func persistEncounters() {
        encounterService.flush()
    }

    func encounter(for id: UUID) -> Encounter? {
        encounters.first {
            $0.id == id
        }
    }
    
    
    // MARK: - Favourites

    var favouriteCount: Int {
        favourites.count
    }

    func isFavourite(_ id: UUID) -> Bool {

        favouriteService.isFavourite(id)
    }

    func favourite(for id: UUID) -> FavouriteProfile? {

        favouriteService.favourite(for: id)
    }

    func toggleFavourite(_ user: NearbyUser) {

        toggleFavourite(
            FavouriteProfile(user: user)
        )
    }

    func toggleFavourite(_ encounter: Encounter) {

        toggleFavourite(
            FavouriteProfile(encounter: encounter)
        )
    }

    func toggleFavourite(_ favourite: FavouriteProfile) {

        guard !isBlocked(favourite.id) else {

            errorMessage =
                "Blocked profiles cannot be added to favourites."

            return
        }

        guard favouriteService.toggle(favourite) else {

            errorMessage = "Unable to update favourite."

            return
        }
    }

    func removeFavourite(_ id: UUID) {

        guard favouriteService.remove(id) else {

            errorMessage = "Unable to remove favourite."

            return
        }
    }

    func clearFavourites() {

        favouriteService.clear()
    }

    func persistFavourites() {

        favouriteService.flush()
    }
    
    
    // MARK: - Blocking

    var blockedProfileCount: Int {

        blockedProfiles.count
    }

    func isBlocked(_ id: UUID) -> Bool {

        blockedProfileService.isBlocked(id)
    }

    @discardableResult
    func blockProfile(
        _ profile: UserProfile
    ) -> Bool {

        guard profile.id != self.profile.id else {

            return false
        }

        guard blockedProfileService.block(profile) else {

            errorMessage = "Unable to block this profile."

            return false
        }

        forgetContact(profile.id)
        do {
            if chatIdentity == self.profile.id, let chatService {
                try chatService.deletePeer(profile.id)
            } else {
                try BluetoothChatStore(localProfileID: self.profile.id).deletePeer(profile.id)
            }
        } catch { chatError = "User blocked, but chat history could not be deleted."; errorMessage = chatError }
        do { try connectionService?.enforceBlockedPeers() }
        catch { errorMessage = error.localizedDescription }
        connectionService?.refreshManagementSnapshot()

        // MARK: - Invalidate Matching

        matchCacheService.invalidate(
            profileID: profile.id
        )

        lastMatchingRequestSignature = nil

        intelligentMatchingCoordinator.invalidate(
            profileID: profile.id
        )

        intelligentMatches.removeValue(
            forKey: profile.id
        )

        // MARK: - Remove Profile

        nearbyUsers.removeAll {
            $0.profile.id == profile.id
        }

        refreshFilteredUsers()

        refreshNearbyOpportunities()

        encounters.removeAll {
            $0.id == profile.id
        }

        favourites.removeAll {
            $0.id == profile.id
        }

        encounterService.remove(
            profileID: profile.id
        )

        if !favouriteService.remove(profile.id) {

            errorMessage = """
                User blocked, but the saved favourite \
                could not be deleted.
                """
        }

        // MARK: - Refresh Matching

        updateMatches(
            discoveryCoordinator.nearbyUsers
        )

        return true
    }
    
    @discardableResult
    func unblockProfile(
        _ id: UUID
    ) -> Bool {

        guard blockedProfileService.unblock(id) else {

            errorMessage = "Unable to unblock this profile."

            return false
        }

        connectionService?.refreshManagementSnapshot()

        if discoveryCoordinator.isDiscovering {

            updateMatches(
                discoveryCoordinator.nearbyUsers
            )
        }

        return true
    }
    
    private func cleanUpBlockedProfiles() {

        for blocked in blockedProfiles {

            encounterService.remove(
                profileID: blocked.id
            )

            favouriteService.remove(blocked.id)
        }
    }
    
    func refreshAvailabilityFilters() {

        guard isDiscovering else {

            availabilityStatuses.removeAll()

            return
        }

        guard filter.availability != nil else {
            return
        }

        let currentStatuses = Dictionary(
            uniqueKeysWithValues: nearbyUsers.map { user in

                (
                    user.profile.id,
                    user.profile.currentAvailability.effectiveStatus
                )
            }
        )

        guard currentStatuses != availabilityStatuses else {
            return
        }

        availabilityStatuses = currentStatuses

        refreshFilteredUsers()
    }
    
    
    // MARK: - Matching
    
    func intelligentMatch(
        for user: NearbyUser
    ) -> IntelligentMatchResult? {

        guard isDiscovering,
              !isBlocked(user.profile.id),

              let result = intelligentMatches[user.profile.id],

              let currentUser = nearbyUsers.first(
                  where: { $0.profile.id == user.profile.id }
              ),

              result.currentSignature ==
                  ProfileMatchingSignature(profile: discoveryProfile),

              result.nearbySignature ==
                  ProfileMatchingSignature(
                      profile: currentUser.profile
                  ) else {

            return nil
        }

        return result
    }

    func compatibilityScore(
        for user: NearbyUser
    ) -> Int {

        intelligentMatch(for: user)?.score ??
            matchResult(for: user).score
    }

    func matchExplanation(
        for user: NearbyUser
    ) -> MatchExplanationResult? {

        intelligentMatch(for: user)?.explanation
    }

    func opportunities(
        for user: NearbyUser
    ) -> [ConnectionOpportunity] {

        intelligentMatch(for: user)?.opportunities ?? []
    }
    
    private func retainValidIntelligentMatches(
        for users: [NearbyUser]
    ) {

        let currentSignature =
            ProfileMatchingSignature(profile: discoveryProfile)

        var validMatches:
            [UUID: IntelligentMatchResult] = [:]

        for user in users {

            let profileID = user.profile.id

            guard !isBlocked(profileID),

                  let result = intelligentMatches[profileID],

                  result.currentSignature ==
                      currentSignature,

                  result.nearbySignature ==
                      ProfileMatchingSignature(
                          profile: user.profile
                      ) else {

                continue
            }

            validMatches[profileID] =
                result.updatingProfile(user.profile)
        }

        if intelligentMatches != validMatches {

            intelligentMatches = validMatches
        }

        refreshNearbyOpportunities()
    }
    
    private func publishMatchedUsers(
        _ users: [NearbyUser],
        updateHistory: Bool = true
    ) {

        let sortedUsers = users.sorted { first, second in

            if first.matchScore != second.matchScore {

                return first.matchScore >
                    second.matchScore
            }

            if first.rssi != second.rssi {

                return first.rssi > second.rssi
            }

            return first.profile.id.uuidString <
                second.profile.id.uuidString
        }

        if activeEvent != nil {
            for user in sortedUsers where eventSeen.count < 5000 || eventSeen.contains(user.profile.id) {
                eventSeen.insert(user.profile.id)
                if user.matchScore >= 75 { eventStrong.insert(user.profile.id) }
            }
        }
        let usersChanged = nearbyUsers != sortedUsers

        if usersChanged {

            nearbyUsers = sortedUsers
        }

        refreshFilteredUsers()

        if updateHistory, isApplicationActive, isDiscovering, discoveryCoordinator.isDiscovering {
            for user in sortedUsers where !isBlocked(user.profile.id) {
                let result = intelligentMatch(for: user)
                if privacyAnalytics { networkingActivity.record(owner: profile.id, profileID: user.profile.id, score: result?.score ?? user.matchScore, types: Set(result?.opportunities.map { $0.type.rawValue } ?? [])) }
                smartNotifications.notify(.match, localID: profile.id, subjectID: user.profile.id, score: result?.score ?? user.matchScore)
                if result?.hasGoalAlignment == true {
                    smartNotifications.notify(.goal, localID: profile.id, subjectID: user.profile.id)
                }
            }
        }

        guard updateHistory,
              usersChanged,
              isDiscovering,
              discoveryCoordinator.isDiscovering else {

            return
        }

        encounterService.record(sortedUsers)

        favouriteService.update(sortedUsers)
    }
    
    private func refreshIntelligentMatching() {

        guard isApplicationActive,
              isDiscovering,
              discoveryCoordinator.isDiscovering else {

            return
        }

        guard !nearbyUsers.isEmpty else {

            resetEmptyMatchingState()

            return
        }

        let profiles = nearbyUsers.map(\.profile)

        let signature = MatchingRequestSignature(
            currentUser: discoveryProfile,
            nearbyUsers: profiles
        )

        guard lastMatchingRequestSignature != signature else {

            return
        }

        lastMatchingRequestSignature = signature

        intelligentMatchingCoordinator.match(
            currentUser: discoveryProfile,
            nearbyUsers: profiles
        ) { [weak self] results in

            guard let self else {
                return
            }

            if results.isEmpty {

                self.lastMatchingRequestSignature = nil
            }

            self.applyIntelligentMatches(results)
        }

        let isMatching =
            intelligentMatchingCoordinator.isMatching

        if isIntelligentMatching != isMatching {

            isIntelligentMatching = isMatching
        }
    }
    
    private func applyIntelligentMatches(
        _ results: [IntelligentMatchResult]
    ) {

        guard isApplicationActive,
              isDiscovering,
              discoveryCoordinator.isDiscovering else {

            return
        }

        if isIntelligentMatching {

            isIntelligentMatching = false
        }

        let currentSignature =
            ProfileMatchingSignature(profile: discoveryProfile)

        let activeUsers = profileDeduplicationService
            .deduplicate(
                blockedProfileService
                    .filter(discoveryCoordinator.nearbyUsers)
                    .filter {
                        $0.profile.id != profile.id
                    }
            )

        let activeProfiles = Dictionary(
            uniqueKeysWithValues: activeUsers.map {
                ($0.profile.id, $0.profile)
            }
        )

        var validMatches:
            [UUID: IntelligentMatchResult] = [:]

        for result in results {

            guard !isBlocked(result.profileID),

                  let activeProfile =
                      activeProfiles[result.profileID],

                  result.currentSignature ==
                      currentSignature,

                  result.nearbySignature ==
                      ProfileMatchingSignature(
                          profile: activeProfile
                      ) else {

                continue
            }

            validMatches[result.profileID] =
                result.updatingProfile(activeProfile)
        }

        if intelligentMatches != validMatches {

            intelligentMatches = validMatches
        }

        // MARK: - Update Compatibility Scores

        let updatedUsers = activeUsers.map { user in

            var updatedUser = user

            if let result =
                validMatches[user.profile.id] {

                updatedUser.matchScore = result.score

            } else {

                updatedUser.matchScore =
                    matchCacheService.match(
                        currentUser: discoveryProfile,
                        nearbyUser: user.profile
                    ).score
            }

            return updatedUser
        }

        publishMatchedUsers(updatedUsers)

        refreshNearbyOpportunities()
    }
    
    private func refreshNearbyOpportunities() {

        let opportunities = intelligentMatches.values
            .flatMap(\.opportunities)
            .filter {
                !isBlocked($0.profile.id)
            }

        let rankedOpportunities =
            opportunityDiscoveryService.rank(
                opportunities
            )

        guard nearbyOpportunities !=
                rankedOpportunities else {

            return
        }

        nearbyOpportunities = rankedOpportunities
    }
    
    private func resetEmptyMatchingState() {

        guard lastMatchingRequestSignature != nil ||
              intelligentMatchingCoordinator.isMatching ||
              !intelligentMatches.isEmpty ||
              !nearbyOpportunities.isEmpty ||
              isIntelligentMatching else {

            return
        }

        lastMatchingRequestSignature = nil

        intelligentMatchingCoordinator.retainProfiles([])

        if !intelligentMatches.isEmpty {

            intelligentMatches.removeAll()
        }

        if !nearbyOpportunities.isEmpty {

            nearbyOpportunities.removeAll()
        }

        if isIntelligentMatching {

            isIntelligentMatching = false
        }
    }
    
    private func clearIntelligentMatching() {

        lastMatchingRequestSignature = nil

        intelligentMatchingCoordinator.clear()

        if !intelligentMatches.isEmpty {

            intelligentMatches.removeAll()
        }

        if !nearbyOpportunities.isEmpty {

            nearbyOpportunities.removeAll()
        }

        if isIntelligentMatching {

            isIntelligentMatching = false
        }
    }
    
    // MARK: - Intelligent Matching Lifecycle

    private func cancelIntelligentMatching() {

        lastMatchingRequestSignature = nil

        intelligentMatchingCoordinator.cancel()

        if isIntelligentMatching {

            isIntelligentMatching = false
        }
    }
    
    
    func handleApplicationDidBecomeActive() {
        guard !personalDataResetInProgress else { return }

        isApplicationActive = true
        validateEvent()
        configureConnections()

        validateDiscoverySession()
        if discoveryPaused {
            discoveryPaused = false
            if discoverySession?.isExpired == false {
                startDiscovery()
                if !isDiscovering && !isStartingDiscovery { stopDiscovery() }
            } else { stopDiscovery() }
        }

        refreshEncounters()

        guard isDiscovering,
              discoveryCoordinator.isDiscovering else {

            return
        }

        updateMatches(
            discoveryCoordinator.nearbyUsers
        )
    }
    
    func handleApplicationDidEnterBackground() {
        guard !personalDataResetInProgress else { return }

        isApplicationActive = false
        chatService?.stop()
        connectionService?.stop()

        // Beta pauses providers without extending the original session.
        if NetworkingBuildConfiguration.cloudNetworkingEnabled, discoverySession?.isExpired == false {
            discoveryPaused = true
            isDiscovering = false
            isStartingDiscovery = false
            discoveryCoordinator.stopDiscovery()
            clearIntelligentMatching()
            nearbyUsers.removeAll()
            filteredUsers.removeAll()
            matchCacheService.clear()
            availabilityStatuses.removeAll()
            encounterService.flush()
            favouriteService.flush()
        } else { stopDiscovery() }
    }
    
    func handleMemoryWarning() {

        lastMatchingRequestSignature = nil

        intelligentMatchingCoordinator.releaseResources()

        intelligentMatches.removeAll()

        nearbyOpportunities.removeAll()

        isIntelligentMatching = false

        matchCacheService.clear()

        guard isDiscovering,
              discoveryCoordinator.isDiscovering else {

            return
        }

        let updatedUsers = nearbyUsers.map { user in

            var updatedUser = user

            updatedUser.matchScore =
                matchCacheService.match(
                    currentUser: discoveryProfile,
                    nearbyUser: user.profile
                ).score

            return updatedUser
        }

        publishMatchedUsers(
            updatedUsers,
            updateHistory: false
        )
    }
}


/// Routes local invitation protocol messages through existing authenticated transports.
@MainActor
final class LocalConnectionTransport: ConnectionTransportProtocol {
    private let bluetooth: any ConnectionTransportProtocol
    private let wifi: any ConnectionTransportProtocol
    init(bluetooth: any ConnectionTransportProtocol, wifi: any ConnectionTransportProtocol) {
        self.bluetooth = bluetooth; self.wifi = wifi
    }
    var receivedConnectionMessagePublisher: AnyPublisher<ReceivedConnectionMessage, Never> {
        bluetooth.receivedConnectionMessagePublisher.merge(with: wifi.receivedConnectionMessagePublisher).eraseToAnyPublisher()
    }
    func canSendConnectionMessage(to profileID: UUID) -> Bool {
        bluetooth.canSendConnectionMessage(to: profileID) || wifi.canSendConnectionMessage(to: profileID)
    }
    func sendConnectionMessage(_ message: ConnectionMessage) async throws {
        if bluetooth.canSendConnectionMessage(to: message.recipientID) {
            do { try await bluetooth.sendConnectionMessage(message); return }
            catch { try Task.checkCancellation(); guard wifi.canSendConnectionMessage(to: message.recipientID) else { throw error } }
        }
        guard wifi.canSendConnectionMessage(to: message.recipientID) else { throw ConnectionTransportError.peerUnavailable }
        try await wifi.sendConnectionMessage(message)
    }
}
