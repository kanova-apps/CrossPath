import SwiftUI

struct ConnectionProfileActions: View {
    @EnvironmentObject private var viewModel: DiscoveryViewModel
    let profile: UserProfile

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let relationship = viewModel.connectionRelationship(for: profile.id)
            let snapshot = viewModel.connectionSnapshot
            VStack(spacing: 8) {
                if relationship == .notConnected {
                    Button { viewModel.connect(to: profile) } label: {
                        Label("Connect", systemImage: "person.badge.plus").frame(maxWidth: .infinity)
                    }.buttonStyle(.borderedProminent)
                } else if relationship == .incomingPending,
                          let request = snapshot.incoming.first(where: { $0.remoteProfile.id == profile.id }) {
                    ConnectionRequestActions(request: request, incoming: true)
                } else if let request = snapshot.sent.first(where: { $0.remoteProfile.id == profile.id }) {
                    Label(relationship.title, systemImage: relationship.icon)
                    ConnectionRequestActions(request: request, incoming: false)
                } else {
                    Label(relationship == .connected ? "Connected locally" : relationship.title, systemImage: relationship.icon)
                        .foregroundStyle(.secondary)
                }
            }.tint(.teal)
        }
    }
}
