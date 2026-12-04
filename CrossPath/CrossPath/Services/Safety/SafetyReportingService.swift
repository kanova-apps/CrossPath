import Foundation
import Security
import CryptoKit

@MainActor final class SafetyReportingService {
    static let shared = SafetyReportingService()
    private var base: URL {
        URL(string: NetworkingBuildConfiguration.environment == .production
            ? "https://gcldsnovshsfrbrdgmhp.supabase.co"
            : "https://pcslyqmvlfeolwixmcyb.supabase.co")!
    }
    private var storage: String {
        // Preserve existing production sessions and pending deletion markers.
        NetworkingBuildConfiguration.environment == .production
            ? "ca.kanova.CrossPath.safety.v1"
            : "ca.kanova.CrossPath.safety.dev.v1"
    }
    private func reportingKey() throws -> String {
        let name = NetworkingBuildConfiguration.environment == .production
            ? "CrossPathSafetyPublishableKey" : "CrossPathSupabaseKey"
        guard let key = Bundle.main.object(forInfoDictionaryKey: name) as? String,
              key.hasPrefix("sb_publishable_"), !key.contains("REPLACE") else { throw Failure.configuration }
        return key
    }
    private var busy = false
    private let transport = URLSession(configuration: .ephemeral)

    struct Receipt: Decodable {
        let success: Bool
        let duplicate: Bool
        let report_id: UUID
    }
    private struct Session: Codable {
        let access_token: String
        let refresh_token: String
        let expires_at: Double?
    }
    private struct Pending: Codable, Equatable {
        let client_report_id: UUID
        let reported_profile_id: String
        let reason: String
        let description: String
        let source: String
    }
    private struct RetryReference: Codable {
        let id: UUID
        let fingerprint: Data
    }
    enum Failure: LocalizedError {
        case configuration, storage, busy, authentication, rateLimit, rejected, unavailable, deletionUnconfirmed
        var errorDescription: String? {
            switch self {
            case .deletionUnconfirmed: "Account deletion could not be confirmed. Contact support before creating another reporting account."
            case .configuration: "Online reporting is not configured. Contact support instead."
            case .storage: "Secure storage is unavailable. Unlock your device and retry."
            case .busy: "Another report is being submitted. Please retry shortly."
            case .authentication: "Unable to authenticate reporting. Please retry or contact support."
            case .rateLimit: "Report limit reached. Please try again later or contact support."
            case .rejected: "The server could not accept this report. Contact support if this continues."
            case .unavailable: "Delivery could not be confirmed. Retry the same report or contact support."
            }
        }
    }

    private func query(_ account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: storage, kSecAttrAccount as String: account,
         kSecAttrSynchronizable as String: false]
    }
    private func read<T: Decodable>(_ type: T.Type, account: String) throws -> T? {
        var q = query(account)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw Failure.storage }
        return try JSONDecoder().decode(type, from: data)
    }
    private func save<T: Encodable>(_ value: T, account: String) throws {
        let data = try JSONEncoder().encode(value)
        let q = query(account)
        let status = SecItemUpdate(q as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecSuccess { return }
        guard status == errSecItemNotFound else { throw Failure.storage }
        var item = q
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else { throw Failure.storage }
    }
    private func request(_ path: String, key: String, token: String? = nil, body: Data) async throws -> (Data, Int) {
        guard let url = URL(string: base.absoluteString + path) else { throw Failure.configuration }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 25)
        request.httpMethod = "POST"
        request.setValue(key, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        request.httpBody = body
        let (data, response) = try await transport.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw Failure.unavailable }
        return (data, http.statusCode)
    }
    private func session(key: String, forceRefresh: Bool = false) async throws -> Session {
        let old = try read(Session.self, account: "session")
        if let old, !forceRefresh, let expiry = old.expires_at, expiry > Date().timeIntervalSince1970 + 60 { return old }
        let path = old == nil ? "/auth/v1/signup" : "/auth/v1/token?grant_type=refresh_token"
        let body = try JSONEncoder().encode(old.map { ["refresh_token": $0.refresh_token] } ?? [:])
        let (data, status) = try await request(path, key: key, body: body)
        if status == 429 { throw Failure.rateLimit }
        guard (200..<300).contains(status), let session = try? JSONDecoder().decode(Session.self, from: data) else { throw Failure.authentication }
        try save(session, account: "session")
        return session
    }
    // Delete only the reporting account. Safety records may be retained by the server.
    func deleteReportingAccount() async throws {
        guard !busy else { throw Failure.busy }
        busy = true
        defer { busy = false }
        guard let old = try read(Session.self, account: "session") else {
            if try read(Bool.self, account: "deletion-pending") == true { throw Failure.deletionUnconfirmed }
            try clearReportingStorage()
            return
        }
        let key = try reportingKey()
        try save(true, account: "deletion-pending")
        var auth = old
        if (old.expires_at ?? 0) <= Date().timeIntervalSince1970 + 60 {
            auth = try await session(key: key, forceRefresh: true)
        }
        let body = Data("{}".utf8)
        var (data, status) = try await request("/functions/v1/delete-reporting-account", key: key, token: auth.access_token, body: body)
        if status == 401 {
            auth = try await session(key: key, forceRefresh: true)
            (data, status) = try await request("/functions/v1/delete-reporting-account", key: key, token: auth.access_token, body: body)
        }
        struct Confirmation: Decodable { let success: Bool }
        guard status == 200, (try? JSONDecoder().decode(Confirmation.self, from: data))?.success == true else {
            throw Failure.deletionUnconfirmed
        }
        try clearReportingStorage()
    }

    private func clearReportingStorage() throws {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                kSecAttrService as String: storage,
                                kSecAttrSynchronizable as String: false]
        let status = SecItemDelete(q as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw Failure.storage }
    }

    func submit(profileID: UUID, reason: ReportReason, details: String, source: String, reportID: UUID) async throws -> Receipt {
        guard !busy else { throw Failure.busy }
        busy = true
        defer { busy = false }
        let key = try reportingKey()
        guard try read(Bool.self, account: "deletion-pending") != true else { throw Failure.deletionUnconfirmed }
        let account = "pending-" + profileID.uuidString
        let canonical = Pending(client_report_id: UUID(uuidString: "00000000-0000-0000-0000-000000000000")!, reported_profile_id: profileID.uuidString, reason: reason.rawValue, description: String(details.prefix(500)), source: source)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let fingerprint = Data(SHA256.hash(data: try encoder.encode(canonical)))
        let old = try read(RetryReference.self, account: account)
        let id = old?.fingerprint == fingerprint ? (old?.id ?? reportID) : reportID
        try save(RetryReference(id: id, fingerprint: fingerprint), account: account)
        let pending = Pending(client_report_id: id, reported_profile_id: canonical.reported_profile_id, reason: canonical.reason, description: canonical.description, source: canonical.source)
        let body = try encoder.encode(pending)
        var auth = try await session(key: key)
        var (data, status) = try await request("/functions/v1/submit-report", key: key, token: auth.access_token, body: body)
        if status == 401 {
            auth = try await session(key: key, forceRefresh: true)
            (data, status) = try await request("/functions/v1/submit-report", key: key, token: auth.access_token, body: body)
        }
        if status == 429 { throw Failure.rateLimit }
        if status == 401 { throw Failure.authentication }
        if (400..<500).contains(status) { throw Failure.rejected }
        guard (status == 200 || status == 201), let receipt = try? JSONDecoder().decode(Receipt.self, from: data), receipt.success else { throw Failure.unavailable }
        // A confirmed delivery ends this retry. A later intentional report gets a new ID.
        // If cleanup fails, retaining the reference is safer than risking duplicate delivery.
        _ = SecItemDelete(query(account) as CFDictionary)
        return receipt
    }
}
