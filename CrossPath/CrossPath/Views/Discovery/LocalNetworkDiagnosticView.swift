import SwiftUI

/// Developer-only screen; do not expose as a people-discovery feature.
struct LocalNetworkDiagnosticView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var service = LocalNetworkPresenceService()
    var body: some View {
        Form {
            Section("Anonymous local network test") {
                Text(service.status)
                LabeledContent("Other service names", value: String(service.peerCount))
                Button(service.isRunning ? "Stop test" : "Start test") {
                    if service.isRunning { service.stop() } else { service.start() }
                }
                Text("Counts unverified Bonjour advertisements, not people. No profile data is exchanged.")
                    .font(.footnote)
            }
        }
        .navigationTitle("Wi-Fi diagnostic")
        .onDisappear { service.stop() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { service.stop() }
        }
    }
}
