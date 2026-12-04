import Supabase

@MainActor
final class SupabaseClientProvider {
    static let shared = SupabaseClientProvider()
    let client: SupabaseClient?
    private init() {
        client = SupabaseConfiguration.load().map {
            SupabaseClient(supabaseURL: $0.url, supabaseKey: $0.publishableKey)
        }
    }
}
