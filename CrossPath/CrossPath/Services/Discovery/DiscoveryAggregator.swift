import Foundation

nonisolated struct DiscoveryAggregator {
    // Providers must verify identities before submitting profiles. UUID alone is not proof.
    func merge(_ snapshots: [[NearbyUser]]) -> [NearbyUser] {
        ProfileDeduplicationService().deduplicate(snapshots.flatMap { $0 })
            .sorted { $0.profile.id.uuidString < $1.profile.id.uuidString }
    }
}
