import Foundation

struct SupabaseConfiguration {
    let url: URL
    let publishableKey: String

    static func load(bundle: Bundle = .main) -> Self? {
        #if DEBUG
        guard let raw = bundle.object(forInfoDictionaryKey: "CrossPathSupabaseURL") as? String,
              let url = URL(string: raw), url.scheme == "https", url.host != nil,
              let key = bundle.object(forInfoDictionaryKey: "CrossPathSupabaseKey") as? String,
              key.hasPrefix("sb_publishable_"), !key.contains("REPLACE") else { return nil }
        return Self(url: url, publishableKey: key)
        #else
        return nil
        #endif
    }
}
