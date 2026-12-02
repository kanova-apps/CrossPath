import Foundation
import Combine

@MainActor final class NetworkingActivityStore: ObservableObject {
    @Published private(set) var rows: [NetworkingActivity] = []
    private var owner: UUID?
    private let defaults: UserDefaults
    init(defaults: UserDefaults = .standard) { self.defaults = defaults }
    private func key(_ id: UUID) -> String { "crosspath.insights.v1." + id.uuidString }
    func load(_ id: UUID) {
        guard owner != id else { return }
        owner = id
        rows = defaults.data(forKey: key(id)).flatMap { try? JSONDecoder().decode([NetworkingActivity].self, from: $0) } ?? []
    }
    func record(owner id: UUID, profileID: UUID, score: Int, types: Set<String>, at now: Date = .now) {
        load(id)
        guard id != profileID else { return }
        let day = Calendar.current.startOfDay(for: now)
        let cutoff = Calendar.current.date(byAdding: .day, value: -89, to: day) ?? day
        var next = rows.filter { $0.day >= cutoff && $0.day <= day }
        if let index = next.firstIndex(where: { $0.profileID == profileID && $0.day == day }) {
            next[index].score = max(next[index].score, min(100, max(0, score)))
            next[index].opportunityTypes.formUnion(types)
        } else {
            next.append(.init(profileID: profileID, day: day, score: min(100, max(0, score)), opportunityTypes: types))
        }
        next = Array(next.sorted { $0.day > $1.day }.prefix(10000))
        guard next != rows else { return }
        if let data = try? JSONEncoder().encode(next) { defaults.set(data, forKey: key(id)); rows = next }
    }
    func remove(_ profileID: UUID, owner id: UUID) {
        load(id)
        let next = rows.filter { $0.profileID != profileID }
        if let data = try? JSONEncoder().encode(next) { defaults.set(data, forKey: key(id)); rows = next }
    }
    func reset(_ id: UUID) { load(id); defaults.removeObject(forKey: key(id)); rows = [] }
}
