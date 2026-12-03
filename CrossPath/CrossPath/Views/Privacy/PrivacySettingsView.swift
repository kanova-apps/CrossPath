import SwiftUI

struct PrivacySettingsView: View {
    @EnvironmentObject private var viewModel: DiscoveryViewModel
    @State private var fingerprint = ""
    @State private var error = ""
    @State private var confirmClear = false
    var body: some View {
        Form {
            Section {
                CrossPathCard {
                    VStack(alignment: .leading, spacing: CrossPathTheme.Spacing.sm) {
                        Image(systemName: "lock.shield")
                            .font(.title2)
                            .foregroundStyle(CrossPathTheme.accent)
                            .accessibilityHidden(true)
                        CrossPathSectionHeader(title: "Privacy & Security", subtitle: "Choose what you share and manage your local data.")
                    }
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            Section("Bluetooth privacy") {
                Toggle("Hide my profile", isOn: Binding(get: { viewModel.privacyHidden }, set: { viewModel.setPrivacyHidden($0) }))
                Text("Hiding stops Bluetooth discovery. First-contact keys are not independently verified.").font(.footnote)
                Toggle("Verified peers only", isOn: Binding(get: { viewModel.verifiedOnlySharing }, set: { viewModel.setVerifiedOnlySharing($0) }))
                Text("Requires independently confirmed keys on this device. Unknown peers cannot receive your profile in this mode. Public bootstrap identifiers remain visible. Public QR generation is disabled.").font(.footnote)
                Toggle("Record networking analytics", isOn: Binding(get: { viewModel.privacyAnalytics }, set: { viewModel.setPrivacyAnalytics($0) }))
            }
            Section("Shared profile fields") {
                ForEach(ProfileSharingField.allCases, id: \.self) { field in
                    Toggle(field.title, isOn: Binding(
                        get: { !viewModel.profileSharingPolicy.hiddenFields.contains(field) },
                        set: { viewModel.setProfileSharing(field, visible: $0) }
                    ))
                }
                Text("Your name and public identity remain visible to peers during discovery. Changing a field stops discovery; restart it to share the updated profile. Previously shared data cannot be recalled. Networking cards respect these fields and always omit availability and event participation.")
                    .font(.footnote)
            }
            Section("Device identity") {
                NavigationLink("Trusted identities") { TrustedIdentitiesView() }
                Button("Show identity fingerprint") {
                    do { fingerprint = try DeviceIdentityService().identity(for: viewModel.profile.id).fingerprint }
                    catch { self.error = error.localizedDescription }
                }
                if !fingerprint.isEmpty { Text(fingerprint).font(.caption.monospaced()).textSelection(.enabled) }
                Text("Compare fingerprints in person. A fingerprint is not proof of a real-world identity.").font(.footnote)
                if !error.isEmpty { Text(error).foregroundStyle(.red) }
            }
            Section("Local activity") {
                NavigationLink("Personal data") { PersonalDataManagementView() }
                Button("Clear activity history", role: .destructive) { confirmClear = true }
                Text("Clears encounters, analytics and event summaries on this device. Does not delete your profile, keys, favourites or connections.").font(.footnote)
            }
        }
        .navigationTitle("Privacy & Security")
        .tint(CrossPathTheme.accent)
        .confirmationDialog("Clear activity history?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Clear history", role: .destructive) { viewModel.clearPrivacyActivity() }
        }
    }
}
