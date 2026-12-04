import SwiftUI
import UIKit

struct ReportUserView: View {
    @EnvironmentObject private var viewModel: DiscoveryViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let profile: UserProfile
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
                }
            }
            Section("Additional Details") {
                TextField("Describe what happened", text: $details, axis: .vertical)
                    .lineLimit(4...8)
                    .onChange(of: details) { _, value in
                        if value.count > 500 { details = String(value.prefix(500)) }
                        consent = false
                        status = ""
                        reportID = UUID()
                    }
                Text("\(details.count)/500 characters").font(.caption)
                Text("Avoid including passwords or unnecessary personal information.").font(.caption)
            }
            Section("Review report") {
                Text(AppConfiguration.supportEmail)
                Text(draft).font(.footnote).textSelection(.enabled)
                Toggle("I agree to share this report with Kanova Support", isOn: $consent)
                Text("Your email app will open with a draft. You must send it yourself. CrossPath cannot confirm delivery. Keep the report ID for follow-up.").font(.caption)
            }
            Section {
                Button("Open Email Draft") {
                    guard consent, let url = ReportService.mailURL(body: draft) else { return }
                    openURL(url) { accepted in
                        status = accepted ? "Email app opened. Send the draft to complete your report." : "Unable to open an email app. Copy the report and send it manually."
                    }
                }.disabled(!consent)
                Button("Copy Report") {
                    guard consent else { return }
                    UIPasteboard.general.string = draft
                    status = "Report copied. Email it to \(AppConfiguration.supportEmail)."
                }.disabled(!consent)
                if !status.isEmpty { Text(status).font(.footnote) }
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
        .navigationTitle("Report User")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } } }
    }
}
