import Foundation

nonisolated enum InsightsPeriod: String, CaseIterable, Identifiable {
    case week = "7 Days", month = "30 Days", retained = "Retained"
    var id: String { rawValue }
    func start(at now: Date, calendar: Calendar = .current) -> Date {
        guard self != .retained else { return .distantPast }
        return calendar.date(byAdding: .day, value: self == .week ? -6 : -29, to: calendar.startOfDay(for: now)) ?? now
    }
}

nonisolated struct NetworkingActivity: Codable, Equatable, Identifiable {
    let profileID: UUID
    let day: Date
    var score: Int
    var opportunityTypes: Set<String>
    var id: String { profileID.uuidString + ":" + String(day.timeIntervalSinceReferenceDate) }
}

nonisolated struct NetworkingInsights {
    let activity: [NetworkingActivity]
    var people: Set<UUID> { Set(activity.map(\.profileID)) }
    var strong: Int { Set(activity.filter { $0.score >= 75 }.map(\.profileID)).count }
    var average: Int? { activity.isEmpty ? nil : Int((Double(activity.reduce(0) { $0 + $1.score }) / Double(activity.count)).rounded()) }
    var opportunities: Int { Set(activity.flatMap { row in row.opportunityTypes.map { row.profileID.uuidString + ":" + $0 } }).count }
    func conversion(connected: Set<UUID>) -> Double? {
        people.isEmpty ? nil : Double(people.intersection(connected).count) / Double(people.count)
    }
}
