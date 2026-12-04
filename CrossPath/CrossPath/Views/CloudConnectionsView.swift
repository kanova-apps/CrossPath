import SwiftUI
import Combine
import Supabase

struct CloudConnectionRow: Decodable, Identifiable, Equatable {
    let id: UUID
    let sender: UUID
    let recipient: UUID
    let status: String
}
struct CloudMessageRow: Decodable, Identifiable, Equatable {
    let id: UUID
    let sender: UUID
    let body: String
}
@MainActor
struct CloudConnectionsView: View {
    @EnvironmentObject private var cloudActivity: CloudActivityStore
    var peer: CloudProfile? = nil
    @State private var rows: [CloudConnectionRow] = []
    @State private var account: UUID?
    @State private var error = ""
    @State private var busy = false
    @State private var loaded = false
    @State private var generation = 0
    private struct Request: Encodable { let p_recipient: UUID }
    private struct Response: Encodable { let p_id: UUID; let p_status: String }

    private var visibleRows: [CloudConnectionRow] {
        rows.filter { row in
            (row.status == "pending" || row.status == "accepted") &&
            (peer == nil || row.sender == peer?.user_id || row.recipient == peer?.user_id)
        }
    }
    var body: some View {
        List {
            if let peer {
                Section("Profile") {
                    Text(peer.display_name).font(.headline)
                    Text(peer.profession)
                    if !peer.bio.isEmpty { Text(peer.bio) }
                    if !peer.interests.isEmpty { Text(peer.interests.joined(separator: ", ")).font(.caption) }
                    if loaded && visibleRows.isEmpty && account != nil && account != peer.user_id {
                        Button("Connect", systemImage: "person.badge.plus") {
                            perform { client in
                                try await client.rpc("crosspath_request", params: Request(p_recipient: peer.user_id)).execute()
                            }
                        }.disabled(busy)
                    }
                }
            }
            if !loaded && error.isEmpty { ProgressView("Loading connections…") }
            if loaded {
                if peer != nil {
                    Section("Connection status") { connectionRows(visibleRows) }
                } else {
                    Section("Incoming requests") {
                        connectionRows(visibleRows.filter { $0.status == "pending" && $0.recipient == account })
                    }
                    Section("Sent requests") {
                        connectionRows(visibleRows.filter { $0.status == "pending" && $0.sender == account })
                    }
                    Section("Connected") {
                        connectionRows(visibleRows.filter { $0.status == "accepted" })
                    }
                }
            }
            if !error.isEmpty { Text(error).foregroundStyle(.red) }
        }.navigationTitle(peer == nil ? "Connections" : "Nearby profile")
        .refreshable { await refresh() }
        .task { while !Task.isCancelled { if !busy { await refresh() }; do { try await Task.sleep(for: .seconds(5)) } catch { break } } }
    }
    @ViewBuilder private func connectionRows(_ items: [CloudConnectionRow]) -> some View {
        if items.isEmpty { Text("None yet").foregroundStyle(.secondary) }
                ForEach(items) { row in
                    VStack(alignment: .leading, spacing: 8) {
                        let other = row.sender == account ? row.recipient : row.sender
                        Text(peer?.display_name ?? "Member · " + String(other.uuidString.prefix(8))).font(.headline)
                        if row.status == "accepted" {
                            Label("Connected", systemImage: "checkmark.circle")
                            if let count = cloudActivity.unread[row.id], count > 0 { Text("\(count) unread").font(.caption.bold()).foregroundStyle(CrossPathTheme.accent) }
                            NavigationLink("Send message") { CloudConversationView(connection: row.id, title: peer?.display_name ?? "Member · " + String(other.uuidString.prefix(8))) }
                        } else if row.recipient == account {
                            Text("Incoming request")
                            Button("Accept") { respond(row, "accepted") }.buttonStyle(.borderless)
                            Button("Decline", role: .destructive) { respond(row, "declined") }.buttonStyle(.borderless)
                        } else {
                            Text("Request sent · Waiting for acceptance")
                            Button("Cancel request", role: .cancel) { respond(row, "cancelled") }.buttonStyle(.borderless)
                        }
                    }.disabled(busy)
                }
    }
    private func refresh() async {
        generation += 1
        let current = generation
        guard let client = SupabaseClientProvider.shared.client else { rows = []; account = nil; loaded = false; error = "Cloud unavailable"; return }
        do {
            let user = try await client.auth.session.user.id
            guard current == generation, !Task.isCancelled else { return }
            if account != user { rows = []; loaded = false; account = user }
            let result: [CloudConnectionRow] = try await client.from("crosspath_connections").select().in("status", values: ["pending", "accepted"]).order("created_at", ascending: false).limit(100).execute().value
            guard !Task.isCancelled, current == generation, try await client.auth.session.user.id == user, current == generation else { return }
            if rows != result { rows = result }; loaded = true; error = ""
        } catch { if current == generation && !Task.isCancelled { rows = []; account = nil; loaded = false; self.error = error.localizedDescription } }
    }
    private func respond(_ row: CloudConnectionRow, _ status: String) {
        perform { client in try await client.rpc("crosspath_respond", params: Response(p_id: row.id, p_status: status)).execute() }
    }
    private func perform(_ operation: @escaping @MainActor (SupabaseClient) async throws -> Void) {
        guard !busy, loaded, let expected = account, let client = SupabaseClientProvider.shared.client else { return }
        busy = true; generation += 1
        Task { defer { busy = false }; do {
            guard try await client.auth.session.user.id == expected else { await refresh(); return }
            try await operation(client); await refresh()
        } catch { let notice = error.localizedDescription; await refresh(); self.error = notice } }
    }
}
@MainActor
struct CloudConversationView: View {
    @EnvironmentObject private var cloudActivity: CloudActivityStore
    let connection: UUID
    var title: String = "Messages"
    @State private var rows: [CloudMessageRow] = []
    @State private var draft = ""
    @State private var error = ""
    @State private var busy = false
    @State private var pendingID = UUID()
    @State private var reportTarget: CloudMessageRow?
    @State private var reportNotice = ""
    @State private var viewer: UUID?
    @State private var live = false
    @State private var refreshGeneration = 0
    private struct Report: Encodable { let p_message: UUID; let p_reason: String }
    private struct Send: Encodable { let p_connection: UUID; let p_id: UUID; let p_body: String }
    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 10) {
                        if rows.isEmpty { Text("Start a conversation").foregroundStyle(.secondary).padding() }
                        ForEach(rows) { row in
                            let outgoing = viewer == row.sender
                            HStack {
                                if outgoing { Spacer(minLength: 36) }
                                Text(row.body)
                                    .padding(12)
                                    .foregroundStyle(outgoing ? Color.white : Color.primary)
                                    .background(outgoing ? Color(red: 0.12, green: 0.38, blue: 0.35) : Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
                                    .contextMenu {
                                        if let viewer, viewer != row.sender {
                                            Button("Report message", role: .destructive) { reportTarget = row }
                                        }
                                    }
                                if !outgoing { Spacer(minLength: 36) }
                            }.id(row.id)
                        }
                    }.padding()
                }
                .onChange(of: rows.last?.id) { _, id in
                    if let id { proxy.scrollTo(id, anchor: .bottom) }
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                Text(live ? "Live updates" : "Periodic refresh").font(.caption).foregroundStyle(.secondary)
                if !reportNotice.isEmpty { Text(reportNotice).font(.caption) }
                if !error.isEmpty { Text(error).font(.caption).foregroundStyle(.red) }
                HStack(alignment: .bottom) {
                    TextField("Message", text: $draft, axis: .vertical)
                        .lineLimit(1...4).textFieldStyle(.roundedBorder).disabled(busy)
                        .onChange(of: draft) { _, _ in pendingID = UUID() }
                    Button(action: send) {
                        Image(systemName: "arrow.up.circle.fill").font(.largeTitle)
                            .frame(minWidth: 44, minHeight: 44)
                    }.accessibilityLabel("Send message")
                        .disabled(busy || viewer == nil || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || draft.count > 2000)
                }
                if draft.count > 2000 { Text("Message exceeds 2,000 characters.").font(.caption).foregroundStyle(.red) }
            }.padding()
        }.navigationTitle(title).navigationBarTitleDisplayMode(.inline).tint(CrossPathTheme.accent)
        .confirmationDialog("Report this message?", isPresented: Binding(get: { reportTarget != nil }, set: { if !$0 { reportTarget = nil } }), titleVisibility: .visible, presenting: reportTarget) { row in
            ForEach(["harassment", "spam", "unsafe", "other"], id: \.self) { reason in
                Button(reason.capitalized) { report(row, reason: reason) }
            }
        } message: { _ in Text("The message and selected reason will be shared with moderators.") }
        .task(id: connection) { await observeMessages() }
        .onDisappear { rows = []; viewer = nil; draft = ""; reportTarget = nil; reportNotice = ""; live = false; refreshGeneration += 1 }
    }
    private func observeMessages() async {
        guard let client = SupabaseClientProvider.shared.client,
              let user = try? await client.auth.session.user.id else { return }
        viewer = user
        let channel = client.realtimeV2.channel("crosspath-messages-\(UUID().uuidString)")
        // RLS limits visible inserts; never display event payloads directly.
        let inserts = channel.postgresChange(InsertAction.self, schema: "public", table: "crosspath_messages")
        await refresh()
        await withTaskGroup(of: Void.self) { group in
            group.addTask { @MainActor in
                do {
                    try await channel.subscribeWithError()
                    guard !Task.isCancelled, viewer == user else { return }
                    live = true
                    await refresh()
                    for await _ in inserts {
                        guard !Task.isCancelled, viewer == user else { break }
                        await refresh()
                    }
                } catch { /* periodic reconciliation remains active */ }
                live = false
            }
            group.addTask { @MainActor in
                for await (_, session) in client.auth.authStateChanges {
                    guard !Task.isCancelled else { break }
                    if session?.user.id != user {
                        clearConversation()
                        break
                    }
                }
            }
            group.addTask { @MainActor in
                while !Task.isCancelled, viewer == user {
                    do { try await Task.sleep(for: .seconds(live ? 30 : 5)) } catch { break }
                    guard !Task.isCancelled else { break }
                    await refresh()
                }
            }
            // A failed subscription must not terminate fallback refresh.
            while !Task.isCancelled, viewer == user {
                do { try await Task.sleep(for: .seconds(5)) } catch { break }
            }
            group.cancelAll()
            await client.realtimeV2.removeChannel(channel)
        }
        live = false
    }
    private func clearConversation() {
        refreshGeneration += 1
        rows = []; viewer = nil; draft = ""; reportTarget = nil; reportNotice = ""; live = false
    }
    private func refresh() async {
        guard let client = SupabaseClientProvider.shared.client, let expected = viewer else { rows = []; return }
        refreshGeneration += 1
        let generation = refreshGeneration
        do {
            let user = try await client.auth.session.user.id
            guard user == expected else { clearConversation(); return }
            let result: [CloudMessageRow] = try await client.from("crosspath_messages").select().eq("connection_id", value: connection.uuidString).order("created_at", ascending: false).limit(100).execute().value
            guard !Task.isCancelled, viewer == expected, generation == refreshGeneration, try await client.auth.session.user.id == user else { return }
            rows = Array(result.reversed()); error = ""
            cloudActivity.markRead(account: user, ids: result.filter { $0.sender != user }.map(\.id))
        } catch { if viewer == expected, generation == refreshGeneration, !Task.isCancelled { rows = []; self.error = error.localizedDescription } }
    }
    private func report(_ row: CloudMessageRow, reason: String) {
        guard let client = SupabaseClientProvider.shared.client, let viewer else { return }
        Task {
            do {
                guard try await client.auth.session.user.id == viewer else { return }
                try await client.rpc("crosspath_report_message", params: Report(p_message: row.id, p_reason: reason)).execute()
                guard try await client.auth.session.user.id == viewer else { return }
                reportNotice = "Report submitted."
            } catch { self.error = error.localizedDescription }
        }
    }
    private func send() {
        guard !busy, let client = SupabaseClientProvider.shared.client, let expected = viewer else { return }
        busy = true
        let payload = Send(p_connection: connection, p_id: pendingID, p_body: draft)
        Task { defer { busy = false }; do {
            guard viewer == expected, try await client.auth.session.user.id == expected else { return }
            try await client.rpc("crosspath_send", params: payload).execute()
            guard viewer == expected, try await client.auth.session.user.id == expected else { return }
            draft = ""; pendingID = UUID(); error = ""; await refresh()
        } catch { self.error = error.localizedDescription } }
    }
}
