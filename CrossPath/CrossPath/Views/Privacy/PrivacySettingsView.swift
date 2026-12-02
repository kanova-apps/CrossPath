import SwiftUI

struct PrivacySettingsView: View {
    @EnvironmentObject private var viewModel: DiscoveryViewModel
    @State private var fingerprint = ""
    @State private var error = ""
    @State private var confirmClear = false
    var body: some View {
        Form {
            Section("Bluetooth privacy") {
                Toggle("Hide my profile", isOn: Binding(get: { viewModel.privacyHidden }, set: { viewModel.setPrivacyHidden($0) }))
                Text("Hiding stops discovery. Visible profiles are not yet encrypted over Bluetooth.").font(.footnote)
                Toggle("Record networking analytics", isOn: Binding(get: { viewModel.privacyAnalytics }, set: { viewModel.setPrivacyAnalytics($0) }))
            }
            Section("Device identity") {
                Button("Show identity fingerprint") {
                    do { fingerprint = try DeviceIdentityService().identity(for: viewModel.profile.id).fingerprint }
                    catch { self.error = error.localizedDescription }
                }
                if !fingerprint.isEmpty { Text(fingerprint).font(.caption.monospaced()).textSelection(.enabled) }
                Text("Compare fingerprints in person. A fingerprint is not proof of a real-world identity.").font(.footnote)
                if !error.isEmpty { Text(error).foregroundStyle(.red) }
            }
            Section("Local activity") {
                Button("Clear activity history", role: .destructive) { confirmClear = true }
                Text("Clears encounters, analytics and event summaries on this device. Does not delete your profile, keys, favourites or connections.").font(.footnote)
            }
        }
        .navigationTitle("Privacy & Security")
        .confirmationDialog("Clear activity history?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Clear history", role: .destructive) { viewModel.clearPrivacyActivity() }
        }
    }
}
