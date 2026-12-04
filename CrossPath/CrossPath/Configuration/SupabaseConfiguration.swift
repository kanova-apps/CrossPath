import Foundation

struct SupabaseConfiguration {
    let url: URL
    let publishableKey: String

    static func load(bundle: Bundle = .main) -> Self? {
        #if DEBUG || CROSSPATH_BETA
        guard let raw = bundle.object(forInfoDictionaryKey: "CrossPathSupabaseURL") as? String,
              let url = URL(string: raw), url.scheme == "https", url.host != nil,
              let key = bundle.object(forInfoDictionaryKey: "CrossPathSupabaseKey") as? String,
              key.hasPrefix("sb_publishable_"), !key.contains("REPLACE") else { return nil }
        guard url.host == "pcslyqmvlfeolwixmcyb.supabase.co", url.port == nil, url.user == nil, url.password == nil,
              url.path.isEmpty || url.path == "/", url.query == nil, url.fragment == nil else { return nil }
        return Self(url: url, publishableKey: key)
        #else
        return nil
        #endif
    }
}
