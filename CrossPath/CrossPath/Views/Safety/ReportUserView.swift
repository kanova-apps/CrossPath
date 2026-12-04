import SwiftUI
import UIKit

struct ReportUserView: View {
    @EnvironmentObject private var viewModel: DiscoveryViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let profile: UserProfile
    var source: String? = nil
    @State private var submitting = false
    @State private var receipt: UUID?
    @State private var reason: ReportReason = .harassment
    @State private var details = ""
    @State private var consent = false
    @State private var status = ""
    @State private var blocked = false
    @State private var reportID = UUID()

    private var draft: String {
        ReportService.draft(profileID: profile.id, reason: reason, details: details, reportID: reportID)
    }

    var body: some View {
        Form {
            Section { LabeledContent("Reporting", value: profile.name) }
            Section("Report Reason") {
                Picker("Reason", selection: $reason) {
                    ForEach(ReportReason.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }.disabled(submitting || receipt != nil)
            }
            Section("Additional Details") {
                TextField("Describe what happened", text: $details, axis: .vertical)
                    .lineLimit(4...8)
                    .disabled(submitting || receipt != nil)
                    .onChange(of: details) { _, value in
                        if value.count > 500 { details = String(value.prefix(500)) }
                        consent = false
                        status = ""
                        reportID = UUID()
                    }
                Text("\(details.count)/500 characters").font(.caption)
                    .accessibilityLabel("\(details.count) of 500 characters")
                Text("Avoid including passwords or unnecessary personal information.").font(.caption)
            }
            Section("Review report") {
                Text(AppConfiguration.supportEmail)
                Text(draft).font(.footnote).textSelection(.enabled)
                Toggle("I agree to share this report with Kanova Support", isOn: $consent)
                    .disabled(submitting || receipt != nil)
                Text("Online reporting uses a pseudonymous Supabase account and sends the profile ID, report reference, reason, details and discovery source to Kanova Support. Email is a manual fallback and does not confirm delivery.").font(.caption)
            }
            Section {
                Button {
                    guard consent, let source else { return }
                    submitting = true
                    status = ""
                    Task {
                        defer { submitting = false }
                        do {
                            let result = try await SafetyReportingService.shared.submit(profileID: profile.id, reason: reason, details: details, source: source, reportID: reportID)
                            receipt = result.report_id
                            status = "Report received. Reference: \(result.report_id.uuidString)"
                        } catch {
                            status = error.localizedDescription
                        }
                    }
                } label: {
                    if submitting {
                        ProgressView("Submitting report…")
                    } else { Text("Submit Report") }
                }.disabled(!consent || submitting || receipt != nil || source == nil)
                if source == nil { Text("Online reporting is unavailable for this discovery source. Use the email fallback.").font(.caption) }
                Button("Open Email Draft") {
                    guard consent, let url = ReportService.mailURL(body: draft) else { return }
                    openURL(url) { accepted in
                        status = accepted ? "Email app opened. Send the draft to complete your report." : "Unable to open an email app. Copy the report and send it manually."
                    }
                }.disabled(!consent || submitting || receipt != nil)
                Button("Copy Report") {
                    guard consent else { return }
                    UIPasteboard.general.string = draft
                    status = "Report copied. Email it to \(AppConfiguration.supportEmail)."
                }.disabled(!consent || submitting || receipt != nil)
                if !status.isEmpty {
                    Text(status)
                        .font(.footnote)
                        .accessibilityAddTraits(.updatesFrequently)
                }
            }
            Section("Protect yourself") {
                Button(blocked || viewModel.isBlocked(profile.id) ? "User Blocked" : "Block User", role: .destructive) {
                    blocked = viewModel.blockProfile(profile)
                    if !blocked { status = "Unable to block this user." }
                }.disabled(blocked || viewModel.isBlocked(profile.id))
                Text("Blocking is independent of reporting and takes effect locally.").font(.caption)
            }
        }
        .onChange(of: reason) { _, _ in
            consent = false
            status = ""
            reportID = UUID()
        }
        .interactiveDismissDisabled(submitting)
        .navigationTitle("Report User")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() }.disabled(submitting) } }
    }
}
