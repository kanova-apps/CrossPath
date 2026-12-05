import Foundation
import Combine
import Supabase

@MainActor
final class AuthenticationViewModel: ObservableObject {
    @Published private(set) var email: String?
    @Published private(set) var busy = false
    @Published private(set) var restoring = true
    @Published private(set) var recovery = false
    @Published private(set) var signedIn = false
    @Published private(set) var message = ""
    @Published private(set) var profileSyncEnabled = false
    @Published private(set) var profileSyncMessage = ""
    enum CodePurpose: Equatable { case signup, recovery }
    @Published private(set) var codePurpose: CodePurpose?
    @Published private(set) var codeEmail = ""
    @Published private(set) var resendAfter = Date.distantPast
    private var accountID: UUID?
    private var observing = false

    func disableProfileSync() {
        profileSyncEnabled = false
        profileSyncMessage = ""
    }

    func syncProfile(_ profile: UserProfile, enable: Bool = false) async {
        guard !busy, signedIn, !recovery, let service, let expectedID = accountID else { return }
        guard enable || profileSyncEnabled else { return }
        guard profile.isValid else { profileSyncMessage = "Save a valid profile first."; return }
        busy = true
        defer { busy = false }
        do {
            let backend = CloudBackendService(client: service.client)
            guard try await backend.accountID() == expectedID, accountID == expectedID, !recovery else { return }
            try await backend.upload(CloudProfile(user_id: expectedID, display_name: profile.name, profession: profile.profession, bio: profile.bio, interests: profile.interests))
            guard accountID == expectedID, signedIn, !recovery else { return }
            profileSyncEnabled = true
            profileSyncMessage = "Profile synchronized."
        } catch {
            guard accountID == expectedID else { return }
            profileSyncMessage = "Cloud sync failed. Your local profile is unchanged. Retry from Cloud Account."
        }
    }
    private let service: AuthenticationService?
    var configured: Bool { service != nil }

    init() {
        service = SupabaseClientProvider.shared.client.map { AuthenticationService(client: $0) }
    }

    func observe() async {
        guard !observing else { return }
        guard let service else { restoring = false; return }
        observing = true
        defer { observing = false }
        for await (event, session) in service.client.auth.authStateChanges {
            if Task.isCancelled { return }
            if event == .passwordRecovery { recovery = true }
            if session == nil && codePurpose != .recovery { recovery = false }
            if accountID != session?.user.id || recovery { disableProfileSync() }
            accountID = session?.user.id
            signedIn = session != nil
            email = session?.user.email
            restoring = false
        }
    }

    func signIn(_ email: String, _ password: String) async {
        await perform { try await $0.signIn(email: email.trimmingCharacters(in: .whitespacesAndNewlines), password: password) }
    }
    func signUp(_ email: String, _ password: String) async {
        let address = email.trimmingCharacters(in: .whitespacesAndNewlines)
        await perform {
            let active = try await $0.signUp(email: address, password: password)
            if !active { self.beginCode(.signup, email: address) }
        }
    }
    private func beginCode(_ purpose: CodePurpose, email: String) {
        codeEmail = email
        codePurpose = purpose
        resendAfter = Date().addingTimeInterval(60)
    }
    func cancelCode() {
        guard !busy else { return }
        codePurpose = nil; codeEmail = ""; message = ""
    }
    func verifyCode(_ code: String) async {
        guard let purpose = codePurpose, code.count == 8,
              code.utf8.allSatisfy({ (48...57).contains($0) }) else { return }
        await perform {
            if purpose == .recovery { self.recovery = true; self.disableProfileSync() }
            do {
                try await $0.verifyCode(email: self.codeEmail, code: code, recovery: purpose == .recovery)
                self.codePurpose = nil; self.codeEmail = ""
            } catch {
                if purpose == .recovery { self.recovery = false }
                throw error
            }
        }
    }
    func resendCode() async {
        guard let purpose = codePurpose, Date() >= resendAfter else { return }
        await perform {
            if purpose == .signup { try await $0.resendConfirmation(email: self.codeEmail) }
            else { try await $0.requestRecovery(email: self.codeEmail) }
            self.resendAfter = Date().addingTimeInterval(60)
        }
    }
    func startConfirmation(_ email: String) async {
        let address = email.trimmingCharacters(in: .whitespacesAndNewlines)
        await perform {
            try await $0.resendConfirmation(email: address)
            self.beginCode(.signup, email: address)
        }
    }
    func signOut() async {
        guard !busy else { return }
        disableProfileSync()
        await perform {
            try? await CloudBackendService(client: $0.client).stopPresence()
            try await $0.signOut()
        }
    }
    func deleteAccount() async {
        guard !busy else { return }
        disableProfileSync()
        await perform(success: "Cloud account deleted. Local data remains on this device.") {
            try await CloudBackendService(client: $0.client).deleteAccount()
        }
    }
    func handleCallback(_ url: URL) async {
        guard url.scheme == "crosspath-auth", url.host == "callback",
              ["/recovery", "/confirmation"].contains(url.path) else { return }
        await perform {
            _ = try await $0.client.auth.session(from: url)
            if url.path == "/recovery" { self.recovery = true }
        }
    }
    func requestRecovery(_ email: String) async {
        let address = email.trimmingCharacters(in: .whitespacesAndNewlines)
        await perform {
            try await $0.requestRecovery(email: address)
            self.beginCode(.recovery, email: address)
        }
    }
    func updatePassword(_ password: String) async {
        await perform(success: "Password updated.") { try await $0.updatePassword(password); self.recovery = false }
    }
    private func perform(success: String = "", _ action: (AuthenticationService) async throws -> Void) async {
        guard !busy, let service else { return }
        busy = true; message = ""
        defer { busy = false }
        do { try await action(service); message = success }
        catch {
            let detail = String(describing: error).lowercased()
            if detail.contains("email_not_confirmed") || detail.contains("email not confirmed") {
                message = "Verify your email first. Use Resend verification code below."
            } else if detail.contains("otp_expired") || detail.contains("expired") || detail.contains("invalid otp") {
                message = "The code is invalid or expired. Request a new code."
            } else if detail.contains("rate_limit") || detail.contains("rate limit") || detail.contains("429") {
                message = "Too many attempts. Wait before requesting another code."
            } else if detail.contains("invalid_credentials") || detail.contains("invalid login credentials") {
                message = "Incorrect email or password."
            } else if error is URLError {
                message = "Network request failed. Check your connection and retry."
            } else {
                message = "The account operation could not be completed. Please retry or contact support."
            }
        }
    }
}
