import SwiftUI

struct CloudAccountView: View {
    @EnvironmentObject private var model: AuthenticationViewModel
    @EnvironmentObject private var discovery: DiscoveryViewModel
    @State private var email = ""
    @State private var password = ""
    @State private var registering = false
    @State private var confirmDelete = false

    var body: some View {
        Form {
            Section { Text("A cloud account is optional for Bluetooth and local network discovery.") }
            if !model.configured {
                Text("Cloud configuration is missing.")
            } else if model.restoring {
                ProgressView("Restoring account…")
            } else if model.recovery {
                Section("Choose a new password") {
                    SecureField("New password", text: $password).textContentType(.newPassword)
                    Button("Update password") { let value = password; password = ""; Task { await model.updatePassword(value) } }
                        .disabled(password.count < 12 || model.busy)
                    Button("Cancel recovery", role: .cancel) { Task { await model.signOut() } }.disabled(model.busy)
                }
            } else if model.signedIn {
                Section("Signed in") {
                    Text(model.email ?? "Cloud account")
                    Button("Sign out", role: .destructive) { Task { await model.signOut() } }.disabled(model.busy)
                }
                Section("Cloud profile synchronization") {
                    Text("Upload your current name, profession, bio and interests to your cloud account. Future saves on this device will update that profile while synchronization is enabled. This does not enable location sharing.").font(.caption)
                    Button(model.profileSyncEnabled ? "Sync current profile now" : "Enable sync and upload current profile") {
                        Task { await model.syncProfile(discovery.profile, enable: true) }
                    }.disabled(model.busy || !discovery.profile.isValid)
                    if model.profileSyncEnabled {
                        Button("Stop automatic synchronization") { model.disableProfileSync() }.disabled(model.busy)
                    }
                    if !model.profileSyncMessage.isEmpty { Text(model.profileSyncMessage) }
                }
                Section("Account management") {
                    Button("Delete cloud account", role: .destructive) { confirmDelete = true }.disabled(model.busy)
                    Text("Cloud deletion does not remove local profiles or messages from this device.").font(.caption)
                }
            } else {
                Section(registering ? "Create account" : "Sign in") {
                    TextField("Email", text: $email).textContentType(.emailAddress).keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField(registering ? "Password (12+ characters)" : "Password", text: $password).textContentType(registering ? .newPassword : .password)
                    Button(registering ? "Create account" : "Sign in") {
                        let address = email, value = password, create = registering
                        password = ""
                        Task { if create { await model.signUp(address, value) } else { await model.signIn(address, value) } }
                    }.disabled(email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || password.count < (registering ? 12 : 1) || model.busy)
                    Button(registering ? "Already have an account?" : "Create an account") { registering.toggle(); password = "" }.disabled(model.busy)
                    Button("Forgot password?") { let address = email; Task { await model.requestRecovery(address) } }.disabled(email.isEmpty || model.busy)
                }
            }
            if model.busy { ProgressView() }
            if !model.message.isEmpty { Text(model.message) }
        }.navigationTitle("Cloud Account")
        .confirmationDialog("Permanently delete your cloud account?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete cloud account", role: .destructive) { Task { await model.deleteAccount() } }
            Button("Cancel", role: .cancel) {}
        }
        .onChange(of: model.signedIn) { _, _ in password = "" }
    }
}
