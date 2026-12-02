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

    // MARK: - Dependencies

    private let discoveryService: BluetoothDiscoveryService

    private let profileStore: ProfileStore

    private let matchingService: MatchingService
    
    private let filterService = DiscoveryFilterService()
    
    private let profileCompletionService = ProfileCompletionService()
    
    private let sessionService = DiscoverySessionService()
    
    private let encounterService = EncounterService()
    
    private let favouriteService = FavouriteService()
    
    private let blockedProfileService = BlockedProfileService()

    private var cancellables = Set<AnyCancellable>()

    // MARK: - Initialization

    // MARK: - Initialization

    init(
        discoveryService: BluetoothDiscoveryService? = nil,
        profileStore: ProfileStore? = nil,
        matchingService: MatchingService = .init()
    ) {
        self.discoveryService = discoveryService ?? .init()
        self.profileStore = profileStore ?? .init()
        self.matchingService = matchingService

        self.profile = self.profileStore.load()

        bind()

        configureSessionService()
        
        cleanUpBlockedProfiles()
    }

    // MARK: - Computed Properties

    var filteredUsers: [NearbyUser] {
        filterService.apply(
            filter,
            to: nearbyUsers,
            currentProfile: profile
        )
    }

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

        nearbyUsers.removeAll()

        encounterService.flush()

        favouriteService.flush()
    }

    func validateDiscoverySession() {
        sessionService.validateSession()
    }
    
    // MARK: - Discovery Filters

    func applyFilter(_ filter: DiscoveryFilter) {
        self.filter = filter
    }

    func resetFilters() {
        filter = .default
    }

    // MARK: - Profile Actions

    @discardableResult
    func saveProfile() -> Bool {

        if let message = discoveryService.validateProfile(profile) {

            errorMessage = message

            return false
        }

        profileStore.save(profile)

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
        matchingService.matchResult(
            currentUser: profile,
            nearbyUser: user.profile
        )
    }

    func commonInterests(
        with user: NearbyUser
    ) -> [String] {
        matchingService.commonInterests(
            profile,
            user.profile
        )
    }

    // MARK: - Error Handling

    func dismissError() {
        errorMessage = nil
    }

    // MARK: - Binding
    
    private func bind() {

        // MARK: - Nearby Users

        discoveryService.$nearbyUsers
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] users in

                self?.updateMatches(users)
            }
            .store(in: &cancellables)

        // MARK: - Discovery State

        discoveryService.$isDiscovering
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isActive in

                self?.handleDiscoveryState(isActive)
            }
            .store(in: &cancellables)

        // MARK: - Bluetooth State

        discoveryService.$bluetoothState
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .assign(to: &$bluetoothState)

        // MARK: - Error Handling

        discoveryService.$errorMessage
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

            guard isStartingDiscovery || wasDiscovering else {
                stopDiscovery()
                return
            }

            isStartingDiscovery = false

            if discoverySession == nil {
                sessionService.start(
                    duration: selectedDuration
                )
            }

        } else if wasDiscovering {

            stopDiscovery()
        }
    }
    
    // MARK: - Matching

    private func updateMatches( _ users: [NearbyUser]) {
        
        guard discoveryService.isDiscovering else {

            nearbyUsers.removeAll()

            return
        }

        let allowedUsers = blockedProfileService
            .filter(users)
            .filter {
                $0.profile.id != profile.id
            }

        nearbyUsers = allowedUsers.map { user in

            var updatedUser = user

            updatedUser.matchScore = matchResult(
                for: user
            ).score

            return updatedUser

        }
        .sorted {

            if $0.matchScore == $1.matchScore {

                return $0.rssi > $1.rssi
            }

            return $0.matchScore > $1.matchScore
        }

        if isDiscovering, discoveryService.isDiscovering {

            encounterService.record(nearbyUsers)

            favouriteService.update(nearbyUsers)
        }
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
    func blockProfile(_ profile: UserProfile) -> Bool {

        guard profile.id != self.profile.id else {
            return false
        }

        guard blockedProfileService.block(profile) else {

            errorMessage = "Unable to block this profile."

            return false
        }

        nearbyUsers.removeAll {
            $0.profile.id == profile.id
        }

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

        return true
    }

    @discardableResult
    func unblockProfile(_ id: UUID) -> Bool {

        guard blockedProfileService.unblock(id) else {

            errorMessage = "Unable to unblock this profile."

            return false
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
}
