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
    private let service: AuthenticationService?
    var configured: Bool { service != nil }

    init() {
        service = SupabaseClientProvider.shared.client.map { AuthenticationService(client: $0) }
    }

    func observe() async {
        guard let service else { restoring = false; return }
        for await (event, session) in await service.client.auth.authStateChanges {
            if Task.isCancelled { return }
            if event == .passwordRecovery { recovery = true }
            if session == nil { recovery = false }
            signedIn = session != nil
            email = session?.user.email
            restoring = false
        }
    }

    func signIn(_ email: String, _ password: String) async {
        await perform { try await $0.signIn(email: email.trimmingCharacters(in: .whitespacesAndNewlines), password: password) }
    }
    func signUp(_ email: String, _ password: String) async {
        await perform(success: "Check your email for a confirmation link if required.") {
            try await $0.signUp(email: email.trimmingCharacters(in: .whitespacesAndNewlines), password: password)
        }
    }
    func signOut() async { await perform { try await $0.signOut() } }
    func requestRecovery(_ email: String) async {
        await perform(success: "If the account is eligible, a recovery email will be sent.") {
            try await $0.requestRecovery(email: email.trimmingCharacters(in: .whitespacesAndNewlines))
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
        catch { message = "The account operation could not be completed. Check your details and connection, then retry." }
    }
}
