import SwiftUI
import Combine
import Supabase

struct CloudConnectionRow: Decodable, Identifiable {
    let id: UUID
    let sender: UUID
    let recipient: UUID
    let status: String
}
struct CloudMessageRow: Decodable, Identifiable {
    let id: UUID
    let sender: UUID
    let body: String
}
@MainActor
struct CloudConnectionsView: View {
    @State private var rows: [CloudConnectionRow] = []
    @State private var account: UUID?
    @State private var target = ""
    @State private var error = ""
    @State private var busy = false
    private struct Request: Encodable { let p_recipient: UUID }
    private struct Response: Encodable { let p_id: UUID; let p_status: String }
    var body: some View {
        List {
            Section("Development request") {
                TextField("Recipient account UUID", text: $target).textInputAutocapitalization(.never).autocorrectionDisabled()
                Button("Send request") { perform { client in
                    guard let id = UUID(uuidString: target) else { return }
                    try await client.rpc("crosspath_request", params: Request(p_recipient: id)).execute()
                }}.disabled(busy || UUID(uuidString: target) == nil)
            }
            Section("Connections") {
                ForEach(rows) { row in
                    VStack(alignment: .leading) {
                        Text((row.sender == account ? row.recipient : row.sender).uuidString).font(.caption)
                        Text(row.status.capitalized)
                        if row.status == "accepted" { NavigationLink("Messages") { CloudConversationView(connection: row.id) } }
                        if row.status == "pending" {
                            if row.recipient == account {
                                Button("Accept") { respond(row, "accepted") }.buttonStyle(.borderless)
                                Button("Decline") { respond(row, "declined") }.buttonStyle(.borderless)
                            } else { Button("Cancel") { respond(row, "cancelled") }.buttonStyle(.borderless) }
                        }
                    }.disabled(busy)
                }
            }
            if !error.isEmpty { Text(error).foregroundStyle(.red) }
        }.navigationTitle("Cloud Connections")
        .refreshable { await refresh() }
        .task { while !Task.isCancelled { await refresh(); do { try await Task.sleep(for: .seconds(5)) } catch { break } } }
    }
    private func refresh() async {
        guard let client = SupabaseClientProvider.shared.client else { rows = []; account = nil; return }
        do {
            let user = try await client.auth.session.user.id
            if account != user { rows = []; account = user }
            let result: [CloudConnectionRow] = try await client.from("crosspath_connections").select().order("created_at", ascending: false).limit(100).execute().value
            guard !Task.isCancelled, try await client.auth.session.user.id == user else { rows = []; return }
            rows = result; error = ""
        } catch { rows = []; account = nil; self.error = error.localizedDescription }
    }
    private func respond(_ row: CloudConnectionRow, _ status: String) {
        perform { client in try await client.rpc("crosspath_respond", params: Response(p_id: row.id, p_status: status)).execute() }
    }
    private func perform(_ operation: @escaping @MainActor (SupabaseClient) async throws -> Void) {
        guard !busy, let client = SupabaseClientProvider.shared.client else { return }
        busy = true
        Task { defer { busy = false }; do { try await operation(client); await refresh() } catch { self.error = error.localizedDescription } }
    }
}
@MainActor
struct CloudConversationView: View {
    let connection: UUID
    @State private var rows: [CloudMessageRow] = []
    @State private var draft = ""
    @State private var error = ""
    @State private var busy = false
    @State private var pendingID = UUID()
    private struct Send: Encodable { let p_connection: UUID; let p_id: UUID; let p_body: String }
    var body: some View {
        VStack {
            List(rows) { row in Text(row.body) }
            if !error.isEmpty { Text(error).font(.caption).foregroundStyle(.red) }
            HStack {
                TextField("Message", text: $draft).disabled(busy).onChange(of: draft) { _, _ in pendingID = UUID() }
                Button("Send") { send() }.disabled(busy || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || draft.count > 2000)
            }.padding()
        }.navigationTitle("Messages")
        .task { while !Task.isCancelled { await refresh(); do { try await Task.sleep(for: .seconds(3)) } catch { break } } }
    }
    private func refresh() async {
        guard let client = SupabaseClientProvider.shared.client else { rows = []; return }
        do {
            let user = try await client.auth.session.user.id
            let result: [CloudMessageRow] = try await client.from("crosspath_messages").select().eq("connection_id", value: connection.uuidString).order("created_at", ascending: false).limit(100).execute().value
            guard !Task.isCancelled, try await client.auth.session.user.id == user else { rows = []; return }
            rows = Array(result.reversed())
        } catch { rows = []; self.error = error.localizedDescription }
    }
    private func send() {
        guard !busy, let client = SupabaseClientProvider.shared.client else { return }
        busy = true
        let payload = Send(p_connection: connection, p_id: pendingID, p_body: draft)
        Task { defer { busy = false }; do {
            try await client.rpc("crosspath_send", params: payload).execute()
            draft = ""; pendingID = UUID(); error = ""; await refresh()
        } catch { self.error = error.localizedDescription } }
    }
}
