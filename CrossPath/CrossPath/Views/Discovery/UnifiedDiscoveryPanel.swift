import SwiftUI
import CoreLocation
import Supabase

// Separate identity namespaces until a verified account-to-peer binding exists.
struct UnifiedDiscoveryEntry: Identifiable, Equatable {
    enum ID: Hashable { case local(UUID), cloud(UUID) }
    let id: ID
    let name: String
    let profession: String
    let interests: [String]
    let source: String
    let score: Int
    static func score(_ a: [String], _ b: [String]) -> Int {
        let x = Set(a.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }.filter { !$0.isEmpty })
        let y = Set(b.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }.filter { !$0.isEmpty })
        let union = x.union(y)
        return union.isEmpty ? 0 : 100 * x.intersection(y).count / union.count
    }
}

struct UnifiedDiscoveryPanel: View {
    @EnvironmentObject private var viewModel: DiscoveryViewModel
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var location = GeographicLocation()
    @State private var enabled = false
    @State private var radius = 5
    @State private var rows: [CloudProfile] = []
    @State private var expires = Date.distantPast
    @State private var message = ""
    @State private var stopping = false
    @State private var query = ""
    @State private var source = "All"
    @State private var minimum = 0
    @State private var pendingBlocks = Set<UUID>()
    @State private var sessionAccount: UUID?
    @State private var generation = UUID()
    @EnvironmentObject private var authentication: AuthenticationViewModel
    private struct Coordinates: Encodable { let p_lat: Double; let p_lon: Double }
    private struct Radius: Encodable { let p_radius: Int }
    private var entries: [UnifiedDiscoveryEntry] {
        let local = viewModel.filteredUsers.map { user in
            UnifiedDiscoveryEntry(id: .local(user.profile.id), name: user.profile.name, profession: user.profile.profession, interests: user.profile.interests, source: user.discoverySource == .localNetwork ? "Wi-Fi" : "Bluetooth", score: UnifiedDiscoveryEntry.score(viewModel.profile.interests, user.profile.interests))
        }
        let cloud = enabled && expires > Date() ? rows.filter { !pendingBlocks.contains($0.user_id) }.map { p in
            UnifiedDiscoveryEntry(id: .cloud(p.user_id), name: p.display_name, profession: p.profession, interests: p.interests, source: "GPS", score: UnifiedDiscoveryEntry.score(viewModel.profile.interests, p.interests))
        } : []
        var seen = Set<UnifiedDiscoveryEntry.ID>()
        return (local + cloud).filter { seen.insert($0.id).inserted }.filter { e in
            (source == "All" || e.source == source) && e.score >= minimum && (query.isEmpty || ([e.name,e.profession] + e.interests).joined(separator: " ").localizedCaseInsensitiveContains(query))
        }.sorted { $0.score == $1.score ? $0.name < $1.name : $0.score > $1.score }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Unified discovery").font(.headline)
            Toggle("Share approximate location", isOn: $enabled).disabled(stopping || !authentication.configured || !authentication.signedIn || authentication.recovery)
            Picker("GPS radius", selection: $radius) { ForEach([1,5,10,15,25], id: \.self) { Text("\($0) km").tag($0) } }.disabled(enabled || stopping)
            Text("GPS is opt-in and shares rounded coordinates with the server. Local and cloud identities are kept separate.").font(.caption)
            if !message.isEmpty { Text(message).font(.caption) }
            if !location.message.isEmpty { Text(location.message).font(.caption) }
            Picker("Source", selection: $source) { ForEach(["All","Bluetooth","Wi-Fi","GPS"], id: \.self) { Text($0).tag($0) } }.pickerStyle(.segmented)
            TextField("Search profiles", text: $query).textFieldStyle(.roundedBorder)
            Stepper("Minimum interest overlap: \(minimum)%", value: $minimum, in: 0...100, step: 10)
            TimelineView(.periodic(from: .now, by: enabled ? 5 : 60)) { _ in
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(entries) { entry in
                        VStack(alignment: .leading) {
                            HStack { Text(entry.name).font(.headline); Spacer(); Text(entry.source).font(.caption) }
                            Text(entry.profession).font(.subheadline)
                            Text("Interest overlap: \(entry.score)%").font(.caption)
                            if case let .cloud(id) = entry.id {
                                Button("Block cloud account", role: .destructive) {
                                    blockCloud(id)
                                }.disabled(sessionAccount == nil || pendingBlocks.contains(id))
                            }
                        }
                        Divider()
                    }
                    if entries.isEmpty { Text("No matching profiles").foregroundStyle(.secondary) }
                }
            }
        }
        .task(id: enabled) { if enabled { await run() } }
        .onChange(of: enabled) { _, value in if !value { stop() } }
        .onChange(of: scenePhase) { _, phase in if phase != .active { enabled = false; stop() } }
        .onDisappear { enabled = false; stop() }
        .onChange(of: authentication.recovery) { _, value in if value { enabled = false; stop() } }
        .onChange(of: authentication.signedIn) { _, _ in enabled = false; stop() }
    }
    @MainActor private func run() async {
        guard let client = SupabaseClientProvider.shared.client else { message = "Cloud unavailable"; enabled = false; return }
        do {
            let account = try await client.auth.session.user.id
            sessionAccount = account
            location.start()
            while enabled && !Task.isCancelled {
                guard try await client.auth.session.user.id == account else { enabled = false; return }
                if let fix = location.location, fix.horizontalAccuracy >= 0, abs(fix.timestamp.timeIntervalSinceNow) < 60 {
                    try Task.checkCancellation()
                    try await client.rpc("crosspath_geo_publish", params: Coordinates(p_lat: (fix.coordinate.latitude*100).rounded()/100, p_lon: (fix.coordinate.longitude*100).rounded()/100)).execute()
                    try Task.checkCancellation()
                    let result: [CloudProfile] = try await client.rpc("crosspath_geo_search", params: Radius(p_radius: radius)).execute().value
                    try Task.checkCancellation()
                    guard enabled, try await client.auth.session.user.id == account else { return }
                    rows = result.filter { !pendingBlocks.contains($0.user_id) }; expires = Date().addingTimeInterval(20); message = "GPS discovery active"
                } else { rows = []; message = "Waiting for location" }
                try await Task.sleep(for: .seconds(15))
            }
        } catch is CancellationError {} catch { rows = []; message = error.localizedDescription; enabled = false }
    }
    @MainActor private func blockCloud(_ peer: UUID) {
        guard let account = sessionAccount, peer != account,
              let client = SupabaseClientProvider.shared.client,
              pendingBlocks.insert(peer).inserted else { return }
        let token = generation
        Task { @MainActor in
            do {
                guard try await client.auth.session.user.id == account else { throw CancellationError() }
                try await CloudBackendService(client: client).block(peer)
                guard generation == token, sessionAccount == account else { return }
                rows.removeAll { $0.user_id == peer }
                // Retain suppression until this discovery session ends, including in-flight searches.
                message = "Cloud account blocked."
            } catch {
                guard generation == token else { return }
                pendingBlocks.remove(peer)
                message = "Cloud block could not be confirmed. Try again."
            }
        }
    }
    @MainActor private func stop() {
        let previousAccount = sessionAccount
        generation = UUID(); sessionAccount = nil; pendingBlocks.removeAll()
        location.stop(); rows = []; expires = .distantPast
        guard !stopping, let previousAccount, let client = SupabaseClientProvider.shared.client else { return }
        stopping = true
        Task { @MainActor in
            defer { stopping = false }
            do {
                guard try await client.auth.session.user.id == previousAccount else { return }
                try await client.rpc("crosspath_geo_stop").execute()
            }
            catch { message = "Stop failed; server visibility expires automatically." }
        }
    }
}
