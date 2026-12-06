import SwiftUI

struct CloudAccountView: View {
    @EnvironmentObject private var model: AuthenticationViewModel
    @EnvironmentObject private var discovery: DiscoveryViewModel
    @State private var email = ""
    @State private var password = ""
    @State private var code = ""
    @State private var confirmation = ""
    @State private var showPassword = false
    private enum Mode: String, CaseIterable { case signIn = "Sign In", signUp = "Create Account", recovery = "Reset Password", verification = "Verify Email" }
    @State private var mode: Mode = .signIn
    private var registering: Bool { mode == .signUp }
    private var validEmail: Bool {
        let parts = email.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "@", omittingEmptySubsequences: false)
        return parts.count == 2 && !parts[0].isEmpty && !parts[1].isEmpty && !email.trimmingCharacters(in: .whitespacesAndNewlines).contains(where: { $0.isWhitespace })
    }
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
                    Button("Cancel", role: .cancel) { code = ""; model.cancelCode(); changeMode(.signIn) }.disabled(model.busy)
                }
            } else if model.recovery {
                Section("Choose a new password") {
                    passwordField("New password", new: true)
                    confirmationField
                    Button("Update password") { let value = password; Task { await model.updatePassword(value); if !model.recovery { clearSecrets() } } }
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
                authenticationForm

            }
            if model.busy { ProgressView() }
            if !model.message.isEmpty { Text(model.message) }
        }.navigationTitle("Cloud Account")
        .confirmationDialog("Permanently delete your cloud account?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete cloud account", role: .destructive) { Task { await model.deleteAccount() } }
            Button("Cancel", role: .cancel) {}
        }
        .onChange(of: model.signedIn) { _, _ in clearSecrets(); changeMode(.signIn) }
        .onChange(of: model.codePurpose) { _, _ in code = "" }
    }
    @ViewBuilder private var authenticationForm: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text(mode == .signIn ? "Welcome back" : mode == .signUp ? "Create your account" : mode == .recovery ? "Reset your password" : "Verify your email")
                    .font(.title2.bold())
                Text(mode == .signIn ? "Sign in to access your cloud account." : mode == .signUp ? "Create an account to access optional cloud features." : "Enter your email to receive a verification code.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }.padding(.vertical, 8)
            if mode == .signIn || mode == .signUp {
                Picker("Account action", selection: Binding(get: { mode }, set: { changeMode($0) })) {
                    Text("Sign In").tag(Mode.signIn)
                    Text("Create Account").tag(Mode.signUp)
                }.pickerStyle(.segmented).disabled(model.busy)
            }
        }
        Section {
            TextField("Email address", text: $email)
                .textContentType(.emailAddress).keyboardType(.emailAddress)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .disabled(model.busy)
            if mode == .signIn || mode == .signUp {
                passwordField(registering ? "Create password" : "Password", new: registering)
                if registering {
                    confirmationField
                    Text("Use at least 8 characters.").font(.caption).foregroundStyle(.secondary)
                    if !confirmation.isEmpty && confirmation != password {
                        Text("Passwords do not match.").font(.caption).foregroundStyle(.red)
                    }
                }
            }
            Button {
                let address = email.trimmingCharacters(in: .whitespacesAndNewlines), value = password, action = mode
                Task {
                    switch action {
                    case .signIn: await model.signIn(address, value)
                    case .signUp: await model.signUp(address, value)
                    case .recovery: await model.requestRecovery(address)
                    case .verification: await model.startConfirmation(address)
                    }
                    if model.signedIn || model.codePurpose != nil { clearSecrets() }
                }
            } label: {
                Text(mode == .signIn ? "Sign In" : mode == .signUp ? "Create Account" : "Send Verification Code")
                    .frame(maxWidth: .infinity).padding(.vertical, 6)
            }.buttonStyle(.borderedProminent)
                .disabled(model.busy || !validEmail || (mode == .signIn && password.isEmpty) || (registering && (password.count < 8 || password != confirmation)))
        }
        Section {
            if mode == .signIn {
                Button("Forgot password?") { changeMode(.recovery) }
                Button("Need to verify your email?") { changeMode(.verification) }
            } else {
                Button("Back to Sign In") { changeMode(.signIn) }
            }
        }.disabled(model.busy)
    }
    private func clearSecrets() { password = ""; confirmation = ""; showPassword = false }
    private func changeMode(_ next: Mode) { clearSecrets(); model.cancelCode(); mode = next }
    private var confirmationField: some View {
        Group {
            if showPassword { TextField("Confirm password", text: $confirmation) }
            else { SecureField("Confirm password", text: $confirmation) }
        }.textContentType(.newPassword).textInputAutocapitalization(.never).autocorrectionDisabled().disabled(model.busy)
    }
    private func passwordField(_ title: String, new: Bool) -> some View {
        HStack {
            Group {
                if showPassword { TextField(title, text: $password) }
                else { SecureField(title, text: $password) }
            }.textContentType(new ? .newPassword : .password)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            Button { showPassword.toggle() } label: {
                Image(systemName: showPassword ? "eye.slash" : "eye")
            }.buttonStyle(.borderless).accessibilityLabel(showPassword ? "Hide password" : "Show password")
        }.disabled(model.busy)
    }
}
