import SwiftUI

struct ConnectionsView: View {
    @EnvironmentObject private var cloudActivity: CloudActivityStore
    @EnvironmentObject private var viewModel: DiscoveryViewModel
    private enum Segment: String, CaseIterable { case chats = "Chats", requests = "Requests", people = "People" }
    @State private var segment: Segment = .chats
    private enum Category: String, CaseIterable, Identifiable {
        case incoming = "Incoming", sent = "Sent", connected = "Connected", history = "History", chats = "Chats"
        var id: Self { self }
        var icon: String {
            switch self {
            case .incoming: "tray.and.arrow.down"
            case .sent: "paperplane"
            case .connected: "person.2"
            case .history: "clock.arrow.circlepath"
            case .chats: "bubble.left.and.bubble.right"
            }
        }
    }
    var body: some View {
        let snapshot = viewModel.connectionSnapshot
        List {
            if NetworkingBuildConfiguration.cloudNetworkingEnabled {
                Section("Online") {
                    NavigationLink { CloudConnectionsView() } label: {
                        HStack {
                            Label("Online connections & messages", systemImage: "globe")
                            Spacer()
                            if cloudActivity.total > 0 { Text("\(cloudActivity.total)").foregroundStyle(CrossPathTheme.accent).font(.caption.bold()) }
                        }
                    }
                }
            }
            
            Section {
                Picker("Connections", selection: $segment) {
                    ForEach(Segment.allCases, id: \.self) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            Section {
                switch segment {
                case .chats:
                    chatRows
                case .requests:
                    categoryLink(.incoming)
                    categoryLink(.sent)
                case .people:
                    categoryLink(.connected)
                    categoryLink(.history)
                }
            } header: {
                Text(segment == .chats ? "Nearby chats" : segment.rawValue)
            } footer: {
                if segment == .chats {
                    Text("Nearby messaging requires a compatible nearby connection.")
                }
            }

            if let error = viewModel.connectionSetupError {
                Section { Text(error).foregroundStyle(.red)
                    Button("Retry setup") { viewModel.configureConnections() }
                }
            }
        }.listStyle(.insetGrouped).navigationTitle("Connections").tint(CrossPathTheme.accent)
    }
    private func categoryLink(_ category: Category) -> some View {
        NavigationLink { categoryView(category) } label: {
            HStack {
                Label(category.rawValue, systemImage: category.icon)
                Spacer()
                if category == .incoming && !viewModel.connectionSnapshot.incoming.isEmpty {
                    Text("\(viewModel.connectionSnapshot.incoming.count)")
                        .font(.caption.bold()).foregroundStyle(CrossPathTheme.accent)
                }
            }
        }
    }

    @ViewBuilder private var chatRows: some View {
        let connections = viewModel.connectionSnapshot.connected
        if connections.isEmpty {
            Text("Connect with someone to start chatting.").foregroundStyle(.secondary)
        }
        ForEach(connections) { connection in
            NavigationLink { BluetoothChatView(connection: connection) } label: {
                HStack(spacing: 12) {
                    Text(connection.profile.initials)
                        .font(.headline)
                        .foregroundStyle(Color(red: 0.25, green: 0.90, blue: 0.83))
                        .frame(width: 48, height: 48)
                        .background(CrossPathTheme.radarBackground, in: Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(connection.profile.name).font(.headline)
                        if let last = viewModel.chatEntries(peer: connection.remoteProfileID, request: connection.requestID).last {
                            Text(ContentModerationService.displayText(last.message.text ?? ""))
                                .lineLimit(1).font(.subheadline).foregroundStyle(.secondary)
                        } else {
                            Text("Start a conversation").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 4)
                    let unread = viewModel.unreadChatCount(peer: connection.remoteProfileID, request: connection.requestID)
                    if unread > 0 {
                        Text("\(unread)").font(.caption.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(CrossPathTheme.accent, in: Capsule())
                            .accessibilityLabel(Text("\(unread) unread messages"))
                    }
                }.padding(.vertical, 4)
            }
        }
    }

    private func categoryView(_ tab: Category) -> some View {
        let snapshot = viewModel.connectionSnapshot
        return List {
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
            case .chats: chatRows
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
        }.listStyle(.insetGrouped).navigationTitle(tab.rawValue).tint(CrossPathTheme.accent)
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
