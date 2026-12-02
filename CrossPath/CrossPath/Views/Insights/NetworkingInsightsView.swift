import SwiftUI
import Charts

struct NetworkingInsightsView: View {
    @EnvironmentObject private var viewModel: DiscoveryViewModel
    @ObservedObject var store: NetworkingActivityStore
    @State private var period: InsightsPeriod = .week
    @State private var confirmReset = false
    var body: some View {
        let now = Date.now
        let start = max(period.start(at: now), Calendar.current.date(byAdding: .day, value: -89, to: Calendar.current.startOfDay(for: now)) ?? now)
        let rows = store.rows.filter { $0.day >= start && $0.day <= now && !viewModel.isBlocked($0.profileID) }
        let insights = NetworkingInsights(activity: rows)
        let connections = Set(viewModel.connectionSnapshot.connected.map(\.remoteProfileID))
        let daily = Dictionary(grouping: rows, by: \.day).mapValues { Set($0.map(\.profileID)).count }
        let types = Dictionary(grouping: rows.flatMap { row in row.opportunityTypes.map { (type: $0, id: row.profileID) } }, by: { $0.type }).mapValues { Set($0.map { $0.id }).count }
        List {
            Picker("Period", selection: $period) { ForEach(InsightsPeriod.allCases) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
            Section("Overview") {
                LabeledContent("People discovered", value: String(insights.people.count))
                LabeledContent("Strong matches (75%+)", value: String(insights.strong))
                LabeledContent("Average daily peak score", value: insights.average.map { "\($0)%" } ?? "—")
                LabeledContent("People currently connected", value: String(insights.people.intersection(connections).count))
                LabeledContent("Connected share", value: insights.conversion(connected: connections).map { $0.formatted(.percent.precision(.fractionLength(1))) } ?? "—")
                LabeledContent("Opportunity pairs", value: String(insights.opportunities))
            }
            Section("Daily unique profiles") {
                if daily.isEmpty { Text("No recorded activity yet.").foregroundStyle(.secondary) }
                else { Chart(daily.keys.sorted(), id: \.self) { day in BarMark(x: .value("Day", day, unit: .day), y: .value("People", daily[day] ?? 0)) }.frame(height: 180) }
            }
            Section("Compatibility trend") {
                Chart(Array(Set(rows.map(\.day))).sorted(), id: \.self) { day in
                    if let average = NetworkingInsights(activity: rows.filter { $0.day == day }).average {
                        LineMark(x: .value("Day", day, unit: .day), y: .value("Score", average))
                        PointMark(x: .value("Day", day, unit: .day), y: .value("Score", average))
                    }
                }.chartYScale(domain: 0...100).frame(height: 160)
            }
            Section("Opportunity types") {
                ForEach(types.keys.sorted(), id: \.self) { type in LabeledContent(OpportunityType(rawValue: type)?.title ?? type, value: String(types[type] ?? 0)) }
            }
            Section("Completed events") {
                ForEach(viewModel.eventHistory.filter { $0.endedAt >= start && $0.endedAt <= now }) { summary in
                    VStack(alignment: .leading) {
                        Text(summary.event.name).font(.headline)
                        Text("\(summary.discoveredCount) discovered · \(summary.strongMatchCount) strong · \(summary.localConnectionCount) local connections").font(.caption)
                    }
                }
            }
            Section { Button("Reset activity analytics", role: .destructive) { confirmReset = true } } footer: { Text("On-device activity since installation, up to 90 days and 10,000 profile-days. Connection share uses current local connection records, not confirmed remote acceptance. Reset does not delete event history or connections.") }
        }
        .navigationTitle("Networking Insights")
        .onAppear { store.load(viewModel.profile.id); viewModel.loadEventHistory() }
        .onChange(of: viewModel.profile.id) { _, id in store.load(id) }
        .confirmationDialog("Reset recorded activity?", isPresented: $confirmReset) { Button("Reset", role: .destructive) { store.reset(viewModel.profile.id) } }
    }
}
