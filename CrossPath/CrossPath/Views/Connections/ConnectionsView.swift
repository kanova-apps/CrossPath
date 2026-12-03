import SwiftUI

struct ConnectionsView: View {
    @EnvironmentObject private var viewModel: DiscoveryViewModel
    @State private var tab: Category = .incoming
    private enum Category: String, CaseIterable, Identifiable {
        case incoming = "Incoming", sent = "Sent", connected = "Connected", history = "History", chats = "Chats"
        var id: Self { self }
    }
    var body: some View {
        let snapshot = viewModel.connectionSnapshot
        List {
            Section {
                CrossPathSectionHeader(title: "Your network", subtitle: "Manage requests and private conversations.")
                Label("Nearby connections and messaging require Bluetooth and compatible devices within range.", systemImage: "info.circle")
                    .font(.caption).foregroundStyle(.secondary)
                if let error = viewModel.connectionSetupError {
                    Text(error).foregroundStyle(.red)
                    Button("Retry setup") { viewModel.configureConnections() }
                }
                Picker("Category", selection: $tab) {
                    ForEach(Category.allCases) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.menu)
            }
            switch tab {
            case .incoming: requestSection(snapshot.incoming, incoming: true, empty: "No incoming requests")
            case .sent: requestSection(snapshot.sent, incoming: false, empty: "No sent requests")
            case .connected:
                if snapshot.connected.isEmpty { Text("No connections yet").foregroundStyle(.secondary) }
                ForEach(snapshot.connected) { connection in
                    NavigationLink { ConnectedContactView(peer: connection.remoteProfileID) } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        ConnectionPersonRow(profile: connection.profile)
                        Text("Connected locally · remote synchronization not guaranteed")
                            .font(.caption).foregroundStyle(.secondary)
                        Text(connection.connectedAt, style: .date).font(.caption)
                    }
                    }
                    NavigationLink {
                        BluetoothChatView(connection: connection)
                    } label: {
                        Label("Message \(connection.profile.name)", systemImage: "message.fill")
                            .font(.headline)
                            .foregroundStyle(CrossPathTheme.accent)
                            .frame(minHeight: 44, alignment: .leading)
                    }
                }
            case .chats:
                if snapshot.connected.isEmpty { Text("Connect with someone to start chatting.").foregroundStyle(.secondary) }
                ForEach(snapshot.connected) { connection in
                    NavigationLink {
                        BluetoothChatView(connection: connection)
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            ConnectionPersonRow(profile: connection.profile)
                            let unread = viewModel.unreadChatCount(peer: connection.remoteProfileID, request: connection.requestID)
                            if unread > 0 { Text("\(unread) unread").font(.caption.bold()).foregroundStyle(CrossPathTheme.accent)
                                .padding(.horizontal, 10).padding(.vertical, 4)
                                .background(CrossPathTheme.accent.opacity(0.12), in: Capsule()) }
                            if let last = viewModel.chatEntries(peer: connection.remoteProfileID, request: connection.requestID).last {
                                Text(ContentModerationService.displayText(last.message.text ?? "")).lineLimit(1).font(.caption).foregroundStyle(.secondary)
                            } else {
                                Text("Start a conversation").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            case .history:
                if snapshot.history.isEmpty { Text("No request history").foregroundStyle(.secondary) }
                ForEach(snapshot.history) { request in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            ConnectionPersonRow(profile: request.remoteProfile)
                            Spacer()
                            ProfileSafetyMenu(profile: request.remoteProfile)
                        }
                        Label(request.status.title, systemImage: request.status.icon)
                        if let state = snapshot.decisionDelivery[request.id] {
                            switch state {
                            case .queued: Text("Response queued")
                            case .awaitingAcknowledgment: Text("Awaiting acknowledgment")
                            case .acknowledged: Text("Response acknowledged")
                            case .unconfirmedOrCompleted: Text("Delivery unconfirmed")
                            case .retryAvailable:
                                Button("Retry response") { viewModel.performConnectionAction { try $0.retryDecisionDelivery(request.id) } }
                            }
                        }
                    }.font(.subheadline)
                }
            }
        }.listStyle(.insetGrouped).navigationTitle("Connections").tint(CrossPathTheme.accent)
    }
    @ViewBuilder private func requestSection(_ requests: [ConnectionRequest], incoming: Bool, empty: String) -> some View {
        if requests.isEmpty { Text(empty).foregroundStyle(.secondary) }
        ForEach(requests) { request in
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                            ConnectionPersonRow(profile: request.remoteProfile)
                            Spacer()
                            ProfileSafetyMenu(profile: request.remoteProfile)
                        }
                Label(request.status.title, systemImage: request.status.icon).font(.caption)
                Text("Expires \(request.expiresAt.formatted(date: .abbreviated, time: .shortened))").font(.caption).foregroundStyle(.secondary)
                ConnectionRequestActions(request: request, incoming: incoming)
            }.padding(.vertical, 4)
        }
    }
}

struct ConnectionPersonRow: View {
    let profile: UserProfile
    var body: some View {
        HStack {
            Text(profile.initials).font(.headline).foregroundStyle(Color(red: 0.25, green: 0.90, blue: 0.83))
                .frame(width: 52, height: 52).background(CrossPathTheme.radarBackground, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading) {
                Text(profile.name).font(.headline)
                Text(profile.profession).font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}

struct ConnectionRequestActions: View {
    @EnvironmentObject private var viewModel: DiscoveryViewModel
    let request: ConnectionRequest
    let incoming: Bool
    var body: some View {
        HStack {
            if incoming && request.status == .pending {
                Button("Accept") { viewModel.performConnectionAction { try $0.acceptRequest(request.id) } }.buttonStyle(.borderedProminent)
                Button("Decline") { viewModel.performConnectionAction { try $0.declineRequest(request.id) } }.buttonStyle(.bordered)
            } else if !incoming {
                if request.status.canRetry {
                    Button("Retry") { viewModel.performConnectionAction { try $0.retryRequest(request.id) } }.buttonStyle(.borderedProminent)
                }
                if request.status.canCancel {
                    Button("Cancel request", role: .destructive) { viewModel.performConnectionAction { try $0.cancelRequest(request.id) } }.buttonStyle(.bordered)
                }
            }
        }.disabled(request.isExpired(at: .now))
    }
}
