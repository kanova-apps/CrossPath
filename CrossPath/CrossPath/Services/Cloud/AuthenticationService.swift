import Foundation
import Supabase

@MainActor
final class AuthenticationService {
    let client: SupabaseClient
    init(client: SupabaseClient) { self.client = client }
    func signIn(email: String, password: String) async throws {
        _ = try await client.auth.signIn(email: email, password: password)
    }
    func signUp(email: String, password: String) async throws -> Bool {
        let response = try await client.auth.signUp(email: email, password: password, redirectTo: URL(string: "crosspath-auth://callback/confirmation"))
        return response.session != nil
    }
    func verifyCode(email: String, code: String, recovery: Bool) async throws {
        _ = try await client.auth.verifyOTP(email: email, token: code, type: recovery ? .recovery : .signup)
    }
    func resendConfirmation(email: String) async throws {
        try await client.auth.resend(email: email, type: .signup)
    }
    func signOut() async throws { try await client.auth.signOut() }
    func requestRecovery(email: String) async throws {
        try await client.auth.resetPasswordForEmail(email, redirectTo: URL(string: "crosspath-auth://callback/recovery")!)
    }
    func updatePassword(_ password: String) async throws {
        _ = try await client.auth.update(user: UserAttributes(password: password))
    }
    func restore() async throws -> Session { try await client.auth.session }
}
