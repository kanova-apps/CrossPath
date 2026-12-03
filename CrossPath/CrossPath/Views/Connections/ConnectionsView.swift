import SwiftUI

struct ConnectionsView: View {
    @EnvironmentObject private var viewModel: DiscoveryViewModel
    @State private var tab: Category = .incoming
    private enum Category: String, CaseIterable, Identifiable {
        case incoming = "Incoming", sent = "Sent", connected = "Connected", history = "History"
        var id: Self { self }
    }
    var body: some View {
        let snapshot = viewModel.connectionSnapshot
        List {
            Section {
                Text("Experimental Bluetooth connections. Use trusted test devices only.")
                    .font(.caption).foregroundStyle(.secondary)
                if let error = viewModel.connectionSetupError {
                    Text(error).foregroundStyle(.red)
                    Button("Retry setup") { viewModel.configureConnections() }
                }
                Picker("Category", selection: $tab) {
                    ForEach(Category.allCases) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented)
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
                }
            case .history:
                if snapshot.history.isEmpty { Text("No request history").foregroundStyle(.secondary) }
                ForEach(snapshot.history) { request in
                    VStack(alignment: .leading, spacing: 8) {
                        ConnectionPersonRow(profile: request.remoteProfile)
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
        }.navigationTitle("Connections").tint(.teal)
    }
    @ViewBuilder private func requestSection(_ requests: [ConnectionRequest], incoming: Bool, empty: String) -> some View {
        if requests.isEmpty { Text(empty).foregroundStyle(.secondary) }
        ForEach(requests) { request in
            VStack(alignment: .leading, spacing: 10) {
                ConnectionPersonRow(profile: request.remoteProfile)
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
            Text(profile.initials).font(.headline).foregroundStyle(.white)
                .frame(width: 48, height: 48).background(.teal, in: Circle())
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
