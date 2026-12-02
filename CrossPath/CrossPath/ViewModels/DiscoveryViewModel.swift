//
//  DiscoveryViewModel.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation
import Combine
import CoreBluetooth

@MainActor
final class DiscoveryViewModel: ObservableObject {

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

    // MARK: - Dependencies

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

        self.discoveryService = discoveryService ?? BluetoothDiscoveryService()

        self.profileStore = profileStore ?? ProfileStore()

        self.sessionService =  sessionService ?? DiscoverySessionService()

        self.encounterService =  encounterService ?? EncounterService()

        self.favouriteService = favouriteService ?? FavouriteService()

        self.blockedProfileService =  blockedProfileService ?? BlockedProfileService()

        self.intelligentMatchingCoordinator =  intelligentMatchingCoordinator ??  IntelligentMatchingCoordinator()

        self.matchCacheService = MatchCacheService(  matchingService: matchingService)

        self.profile = self.profileStore.load()

        bind()

        configureSessionService()

        cleanUpBlockedProfiles()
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
        if isDiscovering || isStartingDiscovery {
            stopDiscovery()
        } else {
            startDiscovery()
        }
    }

    func startDiscovery() {
        guard !isDiscovering,
              !isStartingDiscovery else {
            return
        }

        guard profile.isValid else {
            errorMessage = "Please create your profile first."
            return
        }

        guard bluetoothState == .poweredOn else {
            errorMessage = "Bluetooth is not ready."
            return
        }

        guard saveProfile() else {
            return
        }

        isStartingDiscovery = true

        discoveryService.startDiscovery(profile: profile)
    }

    func stopDiscovery() {

        isStartingDiscovery = false

        isDiscovering = false

        sessionService.stop()

        discoveryService.stopDiscovery()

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

        if let message = discoveryService.validateProfile(profile) {

            errorMessage = message

            return false
        }

        guard profileStore.save(profile) else {

            errorMessage = "Unable to save your profile. Please try again."

            return false
        }

        discoveryService.updateProfile(profile)

        updateMatches(discoveryService.nearbyUsers)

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
            currentUser: profile,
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

        discoveryService.nearbyUsersPublisher
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in

                guard let self else {
                    return
                }

                self.updateMatches(
                    self.discoveryService.nearbyUsers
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
                      self.discoveryService.isDiscovering else {

                    return
                }

                self.updateMatches(
                    self.discoveryService.nearbyUsers
                )
            }
            .store(in: &cancellables)

        // MARK: - Discovery State

        discoveryService.isDiscoveringPublisher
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
            .assign(to: &$bluetoothState)

        // MARK: - Error Handling

        discoveryService.errorMessagePublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] message in

                guard let self,
                      let message else {

                    return
                }

                self.stopDiscovery()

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
                discoveryService.nearbyUsers
            )

        } else if wasDiscovering {

            stopDiscovery()
        }
    }
    
    // MARK: - Matching

    private func updateMatches(
        _ users: [NearbyUser]
    ) {

        guard discoveryService.isDiscovering else {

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
            .filter {
                $0.profile.id != profile.id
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
                    currentUser: profile,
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
            discoveryService.nearbyUsers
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

        if discoveryService.isDiscovering {

            updateMatches(
                discoveryService.nearbyUsers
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
                  ProfileMatchingSignature(profile: profile),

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
            ProfileMatchingSignature(profile: profile)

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

        let usersChanged = nearbyUsers != sortedUsers

        if usersChanged {

            nearbyUsers = sortedUsers
        }

        refreshFilteredUsers()

        guard updateHistory,
              usersChanged,
              isDiscovering,
              discoveryService.isDiscovering else {

            return
        }

        encounterService.record(sortedUsers)

        favouriteService.update(sortedUsers)
    }
    
    private func refreshIntelligentMatching() {

        guard isApplicationActive,
              isDiscovering,
              discoveryService.isDiscovering else {

            return
        }

        guard !nearbyUsers.isEmpty else {

            resetEmptyMatchingState()

            return
        }

        let profiles = nearbyUsers.map(\.profile)

        let signature = MatchingRequestSignature(
            currentUser: profile,
            nearbyUsers: profiles
        )

        guard lastMatchingRequestSignature != signature else {

            return
        }

        lastMatchingRequestSignature = signature

        intelligentMatchingCoordinator.match(
            currentUser: profile,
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
              discoveryService.isDiscovering else {

            return
        }

        if isIntelligentMatching {

            isIntelligentMatching = false
        }

        let currentSignature =
            ProfileMatchingSignature(profile: profile)

        let activeUsers = profileDeduplicationService
            .deduplicate(
                blockedProfileService
                    .filter(discoveryService.nearbyUsers)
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
                        currentUser: profile,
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

        isApplicationActive = true

        validateDiscoverySession()

        refreshEncounters()

        guard isDiscovering,
              discoveryService.isDiscovering else {

            return
        }

        updateMatches(
            discoveryService.nearbyUsers
        )
    }
    
    func handleApplicationDidEnterBackground() {

        isApplicationActive = false

        cancelIntelligentMatching()

        persistEncounters()

        persistFavourites()
    }
    
    func handleMemoryWarning() {

        lastMatchingRequestSignature = nil

        intelligentMatchingCoordinator.releaseResources()

        intelligentMatches.removeAll()

        nearbyOpportunities.removeAll()

        isIntelligentMatching = false

        matchCacheService.clear()

        guard isDiscovering,
              discoveryService.isDiscovering else {

            return
        }

        let updatedUsers = nearbyUsers.map { user in

            var updatedUser = user

            updatedUser.matchScore =
                matchCacheService.match(
                    currentUser: profile,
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
