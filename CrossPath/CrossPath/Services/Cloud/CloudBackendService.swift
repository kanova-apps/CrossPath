import Foundation
import Supabase

struct CloudProfile: Codable {
    let user_id: UUID
    let display_name: String
    let profession: String
    let bio: String
    let interests: [String]
}
private struct CloudDevice: Encodable { let user_id: UUID; let device_id: UUID }
private struct CloudPrivacy: Encodable { let user_id: UUID; let presence_enabled: Bool }
private struct CloudBlock: Codable { let user_id: UUID; let blocked_id: UUID }
private struct Heartbeat: Encodable { let p_device: UUID }

@MainActor
final class CloudBackendService {
    private let client: SupabaseClient
    let deviceID: UUID
    init(client: SupabaseClient) {
        self.client = client
        let key = "crosspath.cloud.installation.\(NetworkingBuildConfiguration.environment == .production ? "production" : "development")"
        let id = UserDefaults.standard.string(forKey: key).flatMap(UUID.init(uuidString:)) ?? UUID()
        UserDefaults.standard.set(id.uuidString, forKey: key)
        deviceID = id
    }
    func accountID() async throws -> UUID { try await client.auth.session.user.id }
    func upload(_ profile: CloudProfile) async throws {
        try await client.from("crosspath_profiles").upsert(profile).execute()
    }
    func download() async throws -> CloudProfile? {
        let id = try await accountID()
        let rows: [CloudProfile] = try await client.from("crosspath_profiles").select().eq("user_id", value: id.uuidString).limit(1).execute().value
        return rows.first
    }
    func registerDevice() async throws {
        let id = try await accountID()
        try await client.from("crosspath_devices").upsert(CloudDevice(user_id: id, device_id: deviceID)).execute()
    }
    func setPresence(_ enabled: Bool) async throws {
        let id = try await accountID()
        try await client.from("crosspath_privacy").upsert(CloudPrivacy(user_id: id, presence_enabled: enabled)).execute()
    }
    func heartbeat() async throws {
        try await client.rpc("crosspath_heartbeat", params: Heartbeat(p_device: deviceID)).execute()
    }
    func stopPresence() async throws {
        let id = try await accountID()
        try await client.from("crosspath_presence").delete().eq("user_id", value: id.uuidString).eq("device_id", value: deviceID.uuidString).execute()
    }
    func block(_ peer: UUID) async throws {
        let id = try await accountID()
        try await client.from("crosspath_blocks").upsert(CloudBlock(user_id: id, blocked_id: peer)).execute()
    }
    func unblock(_ peer: UUID) async throws {
        let id = try await accountID()
        try await client.from("crosspath_blocks").delete().eq("user_id", value: id.uuidString).eq("blocked_id", value: peer.uuidString).execute()
    }
    func blockedAccounts() async throws -> [UUID] {
        let rows: [CloudBlock] = try await client.from("crosspath_blocks").select().execute().value
        return rows.map(\.blocked_id)
    }
    func deleteAccount() async throws {
        let result: DeleteResult = try await client.functions.invoke(
            "delete-account"
        )

        guard result.deleted else {
            throw CocoaError(.fileWriteUnknown)
        }

        try await client.auth.signOut(scope: .local)
    }

    nonisolated private struct DeleteResult: Decodable, Sendable {
        let deleted: Bool
    }
}
