import SwiftUI
import Combine

/// Debug-only verified-peer integration. No change to production discovery or trust.
#if DEBUG
@MainActor
struct VerifiedWiFiDiscoveryPreview: View {
    let filteredProfile: UserProfile
    let allowed: @MainActor (UUID) -> Bool
    @Environment(\.scenePhase) private var scenePhase
    @State private var provider: LocalNetworkDiscoveryProvider?
    @State private var users: [NearbyUser] = []
    @State private var subscriptions = Set<AnyCancellable>()
    @State private var error: String?
    var body: some View {
        List {
            Section("Verified peers only") {
                Text("Shares your supplied discovery profile with independently verified peers on the local network. No physical distance is measured.")
                Button(provider == nil ? "Start Wi-Fi test" : "Stop Wi-Fi test") {
                    if provider == nil { start() } else { stop() }
                }
                if let error { Text(error) }
            }
            Section("Shared network") {
                ForEach(users) { user in
                    Text(user.profile.id.uuidString)
                }
            }
        }
        .navigationTitle("Wi-Fi integration test")
        .onDisappear { stop() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { stop() } }
    }
    private func start() {
        guard scenePhase == .active, provider == nil else { return }
        error = nil
        let next = LocalNetworkDiscoveryProvider(allowed: allowed)
        provider = next
        next.nearbyUsersPublisher.sink { users = $0 }.store(in: &subscriptions)
        next.errorMessagePublisher.sink { error = $0 }.store(in: &subscriptions)
        next.startDiscovery(profile: filteredProfile)
    }
    private func stop() {
        provider?.stopDiscovery()
        subscriptions.removeAll()
        provider = nil
        users = []
    }
}
#endif
