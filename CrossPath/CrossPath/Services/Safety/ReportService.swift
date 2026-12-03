import Foundation

nonisolated enum ReportService {
    static func draft(profileID: UUID, reason: ReportReason, details: String) -> String {
        "CrossPath user report\nProfile ID: \(profileID.uuidString)\nReason: \(reason.title)\n\nDetails:\n\(String(details.prefix(500)))"
    }

    static func mailURL(body: String) -> URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = AppConfiguration.supportEmail
        components.percentEncodedQuery = [
            ("subject", "CrossPath user report"), ("body", body)
        ].map { key, value in
            key + "=" + (value.addingPercentEncoding(withAllowedCharacters: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))) ?? "")
        }.joined(separator: "&")
        return components.url
    }
}
