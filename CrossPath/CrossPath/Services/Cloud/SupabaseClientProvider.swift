import Foundation
import Supabase

@MainActor
final class SupabaseClientProvider {

    static let shared = SupabaseClientProvider()

    let client: SupabaseClient?

    private init() {
        client = SupabaseConfiguration.load().map { configuration in
            SupabaseClient(
                supabaseURL: configuration.url,
                supabaseKey: configuration.publishableKey,
                options: SupabaseClientOptions(
                    auth: .init(
                        storageKey: "crosspath.auth.\(configuration.url.host ?? "invalid")"
                    )
                )
            )
        }
    }
}
