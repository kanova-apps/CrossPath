import SwiftUI

struct CloudAccountView: View {
    @EnvironmentObject private var model: AuthenticationViewModel
    @EnvironmentObject private var discovery: DiscoveryViewModel
    @State private var email = ""
    @State private var password = ""
    @State private var code = ""
    @State private var confirmation = ""
    @State private var showPassword = false
    @State private var registering = false
    @State private var confirmDelete = false

    var body: some View {
        Form {
            Section { Text("A cloud account is optional for Bluetooth and local network discovery.") }
            if !model.configured {
                Text("Cloud configuration is missing.")
            } else if model.restoring {
                ProgressView("Restoring account…")
            } else if let purpose = model.codePurpose {
                Section(purpose == .signup ? "Verify your email" : "Recovery code") {
                    Text("Enter the 8-digit code sent to \(model.codeEmail).")
                    TextField("Verification code", text: $code)
                        .keyboardType(.numberPad).textContentType(.oneTimeCode)
                        .onChange(of: code) { _, value in
                            code = String(value.filter { $0.isASCII && $0.isNumber }.prefix(8))
                        }
                    Button("Verify code") { Task { await model.verifyCode(code) } }
                        .disabled(code.count != 8 || model.busy)
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        let remaining = max(0, Int(ceil(model.resendAfter.timeIntervalSince(context.date))))
                        Button(remaining > 0 ? "Resend in \(remaining)s" : "Resend code") {
                            code = ""; Task { await model.resendCode() }
                        }.disabled(remaining > 0 || model.busy)
                    }
                    Button("Cancel", role: .cancel) { code = ""; model.cancelCode() }.disabled(model.busy)
                }
            } else if model.recovery {
                Section("Choose a new password") {
                    passwordField("New password", new: true)
                    SecureField("Confirm password", text: $confirmation).textContentType(.newPassword)
                    Toggle("Show password", isOn: $showPassword)
                    Button("Update password") { let value = password; password = ""; confirmation = ""; Task { await model.updatePassword(value) } }
                        .disabled(password.count < 8 || password != confirmation || model.busy)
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
                    passwordField(registering ? "Password (8+ characters)" : "Password", new: registering)
                    if registering { SecureField("Confirm password", text: $confirmation).textContentType(.newPassword) }
                    Toggle("Show password", isOn: $showPassword)
                    Button(registering ? "Create account" : "Sign in") {
                        let address = email, value = password, create = registering
                        password = ""; confirmation = ""
                        Task { if create { await model.signUp(address, value) } else { await model.signIn(address, value) } }
                    }.disabled(email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || password.count < (registering ? 8 : 1) || (registering && password != confirmation) || model.busy)
                    Button(registering ? "Already have an account?" : "Create an account") { registering.toggle(); password = ""; confirmation = "" }.disabled(model.busy)
                    Button("Resend verification code") { Task { await model.startConfirmation(email) } }.disabled(email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.busy)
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
        .onChange(of: model.signedIn) { _, _ in password = ""; confirmation = "" }
        .onChange(of: model.codePurpose) { _, _ in code = "" }
    }
    @ViewBuilder private func passwordField(_ title: String, new: Bool) -> some View {
        if showPassword {
            TextField(title, text: $password).textContentType(new ? .newPassword : .password)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
        } else {
            SecureField(title, text: $password).textContentType(new ? .newPassword : .password)
        }
    }
}
