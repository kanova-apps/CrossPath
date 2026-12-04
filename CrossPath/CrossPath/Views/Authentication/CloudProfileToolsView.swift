import SwiftUI

struct CloudProfileToolsView: View {
    @EnvironmentObject private var discovery: DiscoveryViewModel
    @EnvironmentObject private var auth: AuthenticationViewModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var service: CloudBackendService?
    @State private var message = ""
    @State private var busy = false
    @State private var presence = false
    @State private var confirmDelete = false
    @State private var peer = ""
    @State private var blocked: [UUID] = []
    @State private var downloaded: CloudProfile?
    var body: some View {
        Form {
            if auth.signedIn && !auth.recovery {
                Section("Private cloud profile") {
                    Button("Upload current profile") { run { s in
                        let p = discovery.profile
                        let id = try await s.accountID()
                        try await s.upload(CloudProfile(user_id: id, display_name: p.name, profession: p.profession, bio: p.bio, interests: p.interests))
                    }}
                    Button("Preview cloud profile") { run { s in downloaded = try await s.download() }}
                    if let p = downloaded { Text(p.display_name); Text(p.profession); Text(p.bio); Text(p.interests.joined(separator: ", ")) }
                }
                Section("Presence test") {
                    Toggle("Enable presence while on this screen", isOn: $presence).disabled(busy)
                    Text("Presence expires after 90 seconds. Not visible to other accounts yet.").font(.caption)
                }
                Section("Cloud blocking") {
                    TextField("Account UUID", text: $peer).autocorrectionDisabled()
                    Button("Block account") { guard let id = UUID(uuidString: peer) else { return }; run { s in try await s.block(id); blocked = try await s.blockedAccounts() } }.disabled(UUID(uuidString: peer) == nil)
                    Button("Refresh blocked accounts") { run { s in blocked = try await s.blockedAccounts() }}
                    ForEach(blocked, id: \.self) { id in Button("Unblock \(id.uuidString)") { run { s in try await s.unblock(id); blocked = try await s.blockedAccounts() } } }
                }
                Section { Button("Delete cloud account", role: .destructive) { confirmDelete = true }.disabled(presence) }
            } else { Text("Sign in through Cloud Account first.") }
            if busy { ProgressView() }
            Text(message)
        }
        .navigationTitle("Cloud Tools")
        .disabled(busy)
        .onAppear { service = SupabaseClientProvider.shared.client.map { CloudBackendService(client: $0) } }
        .onChange(of: auth.signedIn) { _, _ in presence = false; downloaded = nil; blocked = [] }
        .task(id: presence && scenePhase == .active && auth.signedIn && !auth.recovery) {
            guard let service else { return }
            guard presence && scenePhase == .active && auth.signedIn && !auth.recovery else { try? await service.stopPresence(); return }
            do {
                try await service.registerDevice(); try Task.checkCancellation()
                try await service.setPresence(true)
                while !Task.isCancelled { try Task.checkCancellation(); try await service.heartbeat(); try await Task.sleep(for: .seconds(30)) }
            } catch is CancellationError {} catch { message = "Presence failed."; presence = false }
        }
        .onDisappear { presence = false; if let service { Task { try? await service.stopPresence() } } }
        .confirmationDialog("Permanently delete cloud account and cloud data? Local data remains on this device.", isPresented: $confirmDelete) {
            Button("Delete cloud account", role: .destructive) { run { s in try await s.deleteAccount(); downloaded = nil; blocked = [] } }
        }
    }
    private func run(_ action: @escaping @MainActor (CloudBackendService) async throws -> Void) {
        guard !busy, let service else { return }
        busy = true
        Task { defer { busy = false }; do { try await action(service); message = "Completed." } catch { message = "Operation failed. Check authentication and backend configuration." } }
    }
}
