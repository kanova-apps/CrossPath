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
    // Deduplicate before filtering, with stable ordering for equal scores.
    static func results(_ entries: [Self], source: String, minimum: Int, query: String) -> [Self] {
        var seen = Set<ID>()
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return entries.filter { seen.insert($0.id).inserted }.filter { entry in
            (source == "All" || entry.source == source) && entry.score >= minimum &&
            (search.isEmpty || ([entry.name, entry.profession] + entry.interests).joined(separator: " ").localizedCaseInsensitiveContains(search))
        }.sorted { a, b in
            if a.score != b.score { return a.score > b.score }
            if a.name != b.name { return a.name < b.name }
            return a.stableKey < b.stableKey
        }
    }
    private var stableKey: String {
        switch id {
        case .local(let id): return "local:" + id.uuidString
        case .cloud(let id): return "cloud:" + id.uuidString
        }
    }
    static func score(_ a: [String], _ b: [String]) -> Int {
        let x = Set(a.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }.filter { !$0.isEmpty })
        let y = Set(b.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }.filter { !$0.isEmpty })
        let union = x.union(y)
        return union.isEmpty ? 0 : 100 * x.intersection(y).count / union.count
    }
}

struct UnifiedDiscoveryPanel: View {
    var showResults: Bool = true
    @State private var showLocationSettings = false
    @EnvironmentObject private var viewModel: DiscoveryViewModel
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var location = GeographicLocation()
    @State private var enabled = false
    @State private var worker: Task<Void, Never>?
    @State private var runningSession: UUID?
    @State private var radius = 5
    @State private var rows: [CloudProfile] = []
    @State private var expires = Date.distantPast
    @State private var message = ""
    @State private var stopping = false
    @State private var selectedLocalUser: NearbyUser?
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
        let local = viewModel.isDiscovering ? viewModel.filteredUsers.map { user in
            UnifiedDiscoveryEntry(id: .local(user.profile.id), name: user.profile.name, profession: user.profile.profession, interests: user.profile.interests, source: user.discoverySource == .localNetwork ? "Wi-Fi" : "Bluetooth", score: UnifiedDiscoveryEntry.score(viewModel.profile.interests, user.profile.interests))
        } : []
        let cloud = location.usableFix != nil && enabled && viewModel.isDiscovering && runningSession == viewModel.discoverySession?.id && expires > Date() ? rows.filter { !pendingBlocks.contains($0.user_id) && $0.user_id != sessionAccount }.map { p in
            UnifiedDiscoveryEntry(id: .cloud(p.user_id), name: p.display_name, profession: p.profession, interests: p.interests, source: "GPS", score: UnifiedDiscoveryEntry.score(viewModel.profile.interests, p.interests))
        } : []
        return UnifiedDiscoveryEntry.results(local + cloud, source: source, minimum: minimum, query: query)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Location discovery").font(.headline)
            Toggle("Location discovery (opt-in)", isOn: $enabled)
                .disabled(stopping || worker != nil || viewModel.isDiscovering || viewModel.isStartingDiscovery || !authentication.configured || !authentication.signedIn || authentication.recovery)
            DisclosureGroup("Radius & location privacy", isExpanded: $showLocationSettings) {
                VStack(alignment: .leading, spacing: 8) {
            Picker("GPS radius", selection: $radius) { ForEach([1,5,10,15,25], id: \.self) { Text("\($0) km").tag($0) } }.disabled(stopping || worker != nil || viewModel.isDiscovering || viewModel.isStartingDiscovery)
                    Text("Optional. Rounded coordinates are shared with the server during discovery. A cloud account and Bluetooth or Wi-Fi are required. Local and cloud identities remain separate.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .padding(.top, 8)
            }
            if !message.isEmpty { Text(message).font(.caption) }
            if !location.message.isEmpty { Text(location.message).font(.caption) }
            if showResults {
            Picker("Source", selection: $source) { ForEach(["All","Bluetooth","Wi-Fi","GPS"], id: \.self) { Text($0).tag($0) } }.pickerStyle(.segmented)
            TextField("Search profiles", text: $query).textFieldStyle(.roundedBorder)
            Stepper("Minimum interest overlap: \(minimum)%", value: $minimum, in: 0...100, step: 10)
            TimelineView(.periodic(from: .now, by: enabled ? 5 : 60)) { _ in
                VStack(alignment: .leading, spacing: 10) {
                    let results = entries
                    Text("\(results.count) matching profiles").font(.caption).foregroundStyle(.secondary)
                    ForEach(results) { entry in
                        VStack(alignment: .leading) {
                            HStack { Text(entry.name).font(.headline); Spacer(); Text(entry.source).font(.caption) }
                            Text(entry.profession).font(.subheadline)
                            Text("Interest overlap: \(entry.score)%").font(.caption)
                            if case let .local(id) = entry.id {
                                Button("View profile") {
                                    selectedLocalUser = viewModel.filteredUsers.first { $0.profile.id == id }
                                }
                            }
                            if case let .cloud(id) = entry.id {
                                Button("Block cloud account", role: .destructive) {
                                    blockCloud(id)
                                }.disabled(sessionAccount == nil || pendingBlocks.contains(id))
                            }
                        }
                        Divider()
                    }
                    if results.isEmpty { Text("No matching profiles").foregroundStyle(.secondary) }
                }
            }
            }
        }
        .sheet(item: $selectedLocalUser) { user in
            NavigationStack { NearbyProfileView(user: user) }
                .environmentObject(viewModel)
        }
        .onChange(of: viewModel.discoverySession?.id) { _, id in
            if let id { start(session: id) } else { stop() }
        }
        .onChange(of: viewModel.isDiscovering) { _, active in if !active { stop() } }
        .onChange(of: scenePhase) { _, phase in if phase == .background { stop() } }
        .onDisappear { stop() }
        .onChange(of: location.authorizationUnavailable) { _, unavailable in
            if unavailable { stop() }
        }
        .onChange(of: authentication.recovery) { _, value in if value { stop() } }
        .onChange(of: authentication.signedIn) { _, _ in stop() }
    }
    @MainActor private func start(session: UUID) {
        guard enabled, worker == nil, !stopping, authentication.configured,
              authentication.signedIn, !authentication.recovery,
              viewModel.isDiscovering, viewModel.discoverySession?.id == session else { return }
        runningSession = session
        worker = Task { @MainActor in
            await run(session: session)
            location.stop()
            rows = []; expires = .distantPast
            let account = sessionAccount
            sessionAccount = nil
            // Cleanup runs after the publishing worker has returned, not concurrently with it.
            if let account, let client = SupabaseClientProvider.shared.client {
                let cleanup = Task { @MainActor in
                    do {
                        guard try await client.auth.session.user.id == account else { return }
                        try await client.rpc("crosspath_geo_stop").execute()
                    } catch { message = "Stop could not be confirmed; server visibility expires automatically." }
                }
                await cleanup.value
            }
            runningSession = nil; worker = nil; stopping = false; enabled = false
        }
    }
    @MainActor private func isCurrent(_ session: UUID) -> Bool {
        enabled && !Task.isCancelled && viewModel.isDiscovering &&
        viewModel.discoverySession?.id == session &&
        viewModel.discoverySession?.isExpired == false &&
        authentication.signedIn && !authentication.recovery && scenePhase != .background
    }
    @MainActor private func run(session: UUID) async {
        guard let client = SupabaseClientProvider.shared.client else { message = "Cloud unavailable"; return }
        do {
            let account = try await client.auth.session.user.id
            guard isCurrent(session) else { return }
            sessionAccount = account
            location.start()
            var published = false
            while isCurrent(session) {
                guard try await client.auth.session.user.id == account, isCurrent(session) else { return }
                if location.authorizationUnavailable { return }
                if let fix = location.usableFix {
                    try await client.rpc("crosspath_geo_publish", params: Coordinates(p_lat: (fix.coordinate.latitude*100).rounded()/100, p_lon: (fix.coordinate.longitude*100).rounded()/100)).execute()
                    published = true
                    guard isCurrent(session), location.usableFix != nil else { return }
                    let result: [CloudProfile] = try await client.rpc("crosspath_geo_search", params: Radius(p_radius: radius)).execute().value
                    guard isCurrent(session), try await client.auth.session.user.id == account, isCurrent(session), location.usableFix != nil else { return }
                    rows = result.filter { !pendingBlocks.contains($0.user_id) }; expires = Date().addingTimeInterval(20); message = "GPS discovery active"
                } else {
                    rows = []; expires = .distantPast; message = "Waiting for location"
                    if published { return }
                }
                try await Task.sleep(for: .seconds(15))
            }
        } catch is CancellationError {} catch { rows = []; message = error.localizedDescription }
    }
    @MainActor private func blockCloud(_ peer: UUID) {
        guard enabled, !stopping, let account = sessionAccount, peer != account,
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
        enabled = false
        generation = UUID(); pendingBlocks.removeAll()
        location.stop(); rows = []; expires = .distantPast
        if let worker {
            stopping = true
            worker.cancel()
        }
    }
}
