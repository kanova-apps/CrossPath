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
    var showRadar: Bool = false
    @EnvironmentObject private var viewModel: DiscoveryViewModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var location = GeographicLocation()
    @Binding var enabled: Bool
    @State private var worker: Task<Void, Never>?
    @State private var runningSession: UUID?
    @Binding var radius: Int
    @State private var rows: [CloudProfile] = []
    @State private var expires = Date.distantPast
    @State private var message = ""
    @State private var needsCloudProfile = false
    @State private var stopping = false
    @State private var selectedLocalUser: NearbyUser?
    @Binding var query: String
    @Binding var source: String
    @Binding var minimum: Int
    @Binding var busy: Bool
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
        let cloud = scenePhase == .active && location.usableFix != nil && enabled && viewModel.isDiscovering && runningSession == viewModel.discoverySession?.id && expires > Date() ? rows.filter { !pendingBlocks.contains($0.user_id) && $0.user_id != sessionAccount }.map { p in
            UnifiedDiscoveryEntry(id: .cloud(p.user_id), name: p.display_name, profession: p.profession, interests: p.interests, source: "GPS", score: UnifiedDiscoveryEntry.score(viewModel.profile.interests, p.interests))
        } : []
        return UnifiedDiscoveryEntry.results(local + cloud, source: source, minimum: minimum, query: query)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if enabled || stopping {
                Label(stopping ? "Stopping location discovery…" : (message.isEmpty ? "Location discovery ready" : message), systemImage: "location.circle")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if enabled && needsCloudProfile {
                NavigationLink("Complete cloud profile") { CloudAccountView() }
                Button("Retry location discovery") { reconcile() }.disabled(worker != nil || stopping)
            }
            if showResults || showRadar {
            TimelineView(.periodic(from: .now, by: enabled ? 5 : 60)) { _ in
                VStack(alignment: .leading, spacing: 10) {
                    let results = entries
                    if showRadar {
                        let localResults = results.filter { $0.source != "GPS" }
                        unifiedRadar(localResults)
                    } else if results.isEmpty {
                        emptyResults
                    } else {
                        Text(results.count == 1 ? "1 matching profile" : "\(results.count) matching profiles")
                            .font(.caption).foregroundStyle(.secondary)
                        ForEach(results) { entry in
                            if case let .local(id) = entry.id {
                                Button {
                                    selectedLocalUser = viewModel.filteredUsers.first { $0.profile.id == id }
                                } label: { resultRow(entry) }
                                .buttonStyle(.plain)
                            } else if case let .cloud(id) = entry.id,
                                      let profile = rows.first(where: { $0.user_id == id }) {
                                NavigationLink { CloudConnectionsView(peer: profile) } label: { resultRow(entry) }
                                    .buttonStyle(.plain)
                                Button("Block cloud account", role: .destructive) { blockCloud(id) }
                                    .disabled(sessionAccount == nil || pendingBlocks.contains(id))
                                    .font(.caption)
                            }
                            if entry.id != results.last?.id { Divider() }
                        }
                    }
                }
            }
            }
        }
        .sheet(item: $selectedLocalUser) { user in
            NavigationStack { NearbyProfileView(user: user) }
                .environmentObject(viewModel)
        }
        .onChange(of: worker != nil || stopping, initial: true) { _, value in busy = value }
        .onChange(of: viewModel.discoverySession?.id, initial: true) { _, _ in reconcile() }
        .onChange(of: viewModel.isDiscovering) { _, _ in reconcile() }
        .onChange(of: enabled) { _, _ in reconcile() }
        .onChange(of: scenePhase) { _, _ in reconcile() }
        .onDisappear { stop() }
        .onChange(of: location.authorizationUnavailable) { _, unavailable in
            if unavailable { enabled = false; viewModel.stopDiscovery(); stop() }
        }
        .onChange(of: authentication.recovery) { _, value in if value { enabled = false; viewModel.stopDiscovery(); stop() } }
        .onChange(of: authentication.signedIn) { _, _ in enabled = false; viewModel.stopDiscovery(); stop() }

    }
    private let navy = Color(red: 0.05, green: 0.075, blue: 0.14)
    private let mint = Color(red: 0.47, green: 0.87, blue: 0.83)

    private var emptyResults: some View {
        let filtered = source != "All" || minimum > 0 || !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewModel.hasActiveFilters
        return ContentUnavailableView(
            viewModel.isDiscovering ? (filtered ? "No matching profiles" : "Looking for people") : (viewModel.isStartingDiscovery ? "Starting discovery" : viewModel.discoveryPaused ? "Discovery paused" : "Ready to discover"),
            systemImage: filtered && viewModel.isDiscovering ? "line.3.horizontal.decrease.circle" : "scope",
            description: Text(viewModel.isDiscovering ? (filtered ? "Try adjusting your discovery filters." : "New matches will appear here automatically.") : "Use the discovery controls above to manage your session.")
        )
        .frame(maxWidth: .infinity)
    }

    private func resultRow(_ entry: UnifiedDiscoveryEntry) -> some View {
        HStack(spacing: 10) {
            Text(entry.name.split(separator: " ").prefix(2).compactMap { $0.first }.map(String.init).joined().uppercased())
                .font(.headline).foregroundStyle(mint)
                .frame(width: 44, height: 44).background(navy, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.name).font(.headline).foregroundStyle(.primary)
                if !entry.profession.isEmpty { Text(entry.profession).font(.subheadline).foregroundStyle(.secondary) }
                Label(entry.source == "GPS" ? "Location" : entry.source, systemImage: entry.source == "GPS" ? "location.fill" : entry.source == "Wi-Fi" ? "wifi" : "antenna.radiowaves.left.and.right")
                    .font(.caption).foregroundStyle(CrossPathTheme.accent)
            }
            Spacer(minLength: 4)
            VStack(spacing: 3) {
                ZStack {
                    Circle().stroke(Color.secondary.opacity(0.15), lineWidth: 3)
                    Circle().trim(from: 0, to: CGFloat(max(0, min(100, entry.score))) / 100)
                        .stroke(Color.secondary, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90))
                    Text("\(entry.score)%").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                }.frame(width: 46, height: 46)
                Text("Overlap").font(.caption2).foregroundStyle(.secondary)
            }.accessibilityLabel("Interest overlap \(entry.score) percent")
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }

    private func unifiedRadar(_ results: [UnifiedDiscoveryEntry]) -> some View {
        VStack(spacing: 8) {
            Text(results.count == 1 ? "1 local profile" : "\(results.count) local profiles").font(.caption).foregroundStyle(mint)
            GeometryReader { geometry in
                let size = min(geometry.size.width, geometry.size.height)
                ZStack {
                    ForEach(1...3, id: \.self) { ring in
                        Circle().stroke(mint.opacity(0.35), lineWidth: 1)
                            .frame(width: size * CGFloat(ring) / 3, height: size * CGFloat(ring) / 3)
                    }
                    if viewModel.isDiscovering && scenePhase == .active && !reduceMotion {
                        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                            let phase = context.date.timeIntervalSinceReferenceDate
                                .truncatingRemainder(dividingBy: 4)
                            Circle()
                                .fill(AngularGradient(
                                    gradient: Gradient(stops: [
                                        .init(color: .clear, location: 0),
                                        .init(color: .clear, location: 0.75),
                                        .init(color: mint.opacity(0.32), location: 1)
                                    ]),
                                    center: .center
                                ))
                                .rotationEffect(.degrees(phase * 90))
                        }
                        .frame(width: size, height: size)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }
                    Image(systemName: "location.circle.fill").foregroundStyle(mint)
                    ForEach(Array(results.prefix(8).enumerated()), id: \.element.id) { index, entry in
                        let angle = Double(index) * 2 * Double.pi / Double(max(1, min(results.count, 8))) - Double.pi / 2
                        radarMarker(entry)
                            .position(x: geometry.size.width / 2 + CGFloat(cos(angle)) * size * 0.33,
                                      y: geometry.size.height / 2 + CGFloat(sin(angle)) * size * 0.33)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .aspectRatio(1, contentMode: .fit)
            .accessibilityLabel("Nearby profiles radar")
            Text("Illustrative positions only — not actual direction or distance.")
                .font(.caption).foregroundStyle(.secondary)
            if results.count > 8 {
                Text("Showing 8 of \(results.count) profiles. Switch to List to see everyone.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .environment(\.colorScheme, .dark)
        .background(navy, in: RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder private func radarMarker(_ entry: UnifiedDiscoveryEntry) -> some View {
        if case let .local(id) = entry.id {
            Button {
                selectedLocalUser = viewModel.filteredUsers.first { $0.profile.id == id }
            } label: { markerLabel(entry) }.buttonStyle(.plain)
        } else if case let .cloud(id) = entry.id,
                  let profile = rows.first(where: { $0.user_id == id }) {
            NavigationLink { CloudConnectionsView(peer: profile) } label: { markerLabel(entry) }
                .buttonStyle(.plain)
        }
    }

    private func markerLabel(_ entry: UnifiedDiscoveryEntry) -> some View {
        VStack(spacing: 2) {
            Image(systemName: entry.source == "GPS" ? "location.circle.fill" : entry.source == "Wi-Fi" ? "wifi.circle.fill" : "person.crop.circle.fill")
                .font(.title2).foregroundStyle(mint)
            Text(entry.name).font(.caption2).lineLimit(1).frame(maxWidth: 72)
            Text(entry.source).font(.caption2).foregroundStyle(.secondary)
        }
        .padding(4)
        .background(Color(red: 0.12, green: 0.21, blue: 0.27), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityLabel("\(entry.name), \(entry.source)")
    }

    @MainActor private func reconcile() {
        if enabled, scenePhase == .active, viewModel.isDiscovering,
           let session = viewModel.discoverySession, !session.isExpired {
            start(session: session.id)
        } else { stop() }
    }
    @MainActor private func start(session: UUID) {
        guard enabled, worker == nil, !stopping, authentication.configured,
              authentication.signedIn, !authentication.recovery,
              scenePhase == .active, viewModel.isDiscovering, viewModel.discoverySession?.id == session else { return }
        needsCloudProfile = false
        runningSession = session
        message = "Waiting for location"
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
            runningSession = nil; worker = nil; stopping = false
            if message == "GPS discovery active" || message == "Waiting for location" { message = "Location discovery stopped" }
            if enabled, scenePhase == .active, viewModel.isDiscovering, let current = viewModel.discoverySession, !current.isExpired {
                // Restart only after cancellation cleanup, not after a terminal failure.
                if session != current.id || Task.isCancelled { reconcile() }
            }
        }
    }
    @MainActor private func isCurrent(_ session: UUID) -> Bool {
        enabled && !Task.isCancelled && viewModel.isDiscovering &&
        viewModel.discoverySession?.id == session &&
        viewModel.discoverySession?.isExpired == false &&
        authentication.signedIn && !authentication.recovery && scenePhase == .active
    }
    @MainActor private func run(session: UUID) async {
        guard let client = SupabaseClientProvider.shared.client else { message = "Cloud unavailable"; return }
        do {
            let account = try await client.auth.session.user.id
            let cloudProfile = try await CloudBackendService(client: client).download()
            guard isCurrent(session), try await client.auth.session.user.id == account, isCurrent(session) else { return }
            guard cloudProfile != nil else {
                needsCloudProfile = true
                message = "Cloud profile required for location discovery"
                return
            }
            location.start()
            while isCurrent(session) {
                if location.authorizationUnavailable { return }
                do {
                let account = try await client.auth.session.user.id
                guard isCurrent(session) else { return }
                if let previous = sessionAccount, previous != account { enabled = false; return }
                sessionAccount = account
                if let fix = location.usableFix {
                    try await client.rpc("crosspath_geo_publish", params: Coordinates(p_lat: (fix.coordinate.latitude*100).rounded()/100, p_lon: (fix.coordinate.longitude*100).rounded()/100)).execute()
                    guard isCurrent(session) else { return }
                    guard location.usableFix != nil else { rows = []; expires = .distantPast; message = "Waiting for location"; try await Task.sleep(for: .seconds(15)); continue }
                    let result: [CloudProfile] = try await client.rpc("crosspath_geo_search", params: Radius(p_radius: radius)).execute().value
                    guard isCurrent(session), try await client.auth.session.user.id == account, isCurrent(session) else { return }
                    guard location.usableFix != nil else { rows = []; expires = .distantPast; message = "Waiting for location"; try await Task.sleep(for: .seconds(15)); continue }
                    rows = result.filter { !pendingBlocks.contains($0.user_id) }; expires = Date().addingTimeInterval(20); message = "GPS discovery active"
                } else {
                    rows = []; expires = .distantPast; message = "Waiting for location"
                    location.retryFix()
                }
                } catch is CancellationError { return } catch {
                    guard isCurrent(session) else { return }
                    rows = []; expires = .distantPast
                    if error.localizedDescription.localizedCaseInsensitiveContains("profile required") {
                        needsCloudProfile = true
                        message = "Cloud profile required for location discovery"
                        return
                    }
                    message = "GPS retrying: \(error.localizedDescription)"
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
        message = viewModel.discoveryPaused || scenePhase != .active ? "Location discovery paused" : "Location discovery stopped"
        generation = UUID(); pendingBlocks.removeAll()
        location.stop(); rows = []; expires = .distantPast
        if let worker {
            stopping = true
            worker.cancel()
        }
    }
}
