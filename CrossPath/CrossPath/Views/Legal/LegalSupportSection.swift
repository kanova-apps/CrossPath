import SwiftUI
import Foundation

struct LegalSupportSection: View {
    var body: some View {
        Section("Legal & Support") {
            NavigationLink { LegalTextView(title: "Privacy Policy", content: CrossPathLegalText.privacy, websiteURL: AppConfiguration.privacyPolicyURL) } label: { Label("Privacy Policy", systemImage: "hand.raised") }
            NavigationLink { LegalTextView(title: "Terms of Use", content: CrossPathLegalText.terms, websiteURL: AppConfiguration.termsOfUseURL) } label: { Label("Terms of Use", systemImage: "doc.text") }
            NavigationLink { LegalTextView(title: "Community Guidelines", content: CrossPathLegalText.guidelines, websiteURL: AppConfiguration.communityGuidelinesURL) } label: { Label("Community Guidelines", systemImage: "person.2") }
            NavigationLink { CrossPathSupportView() } label: { Label("Contact Support", systemImage: "envelope") }
            NavigationLink { CrossPathSupportView(privacyRequest: true) } label: { Label("Privacy Requests", systemImage: "lock.shield") }
            NavigationLink { CrossPathAboutView() } label: { Label("About CrossPath", systemImage: "info.circle") }
        }
    }
}

private struct LegalTextView: View {
    let title: String
    let content: String
    let websiteURL: URL
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Link(destination: websiteURL) {
                    Label("View online version", systemImage: "safari")
                }
                Text("Offline reference. Visit the website for the latest published version.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text(content)
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }.navigationTitle(title).navigationBarTitleDisplayMode(.inline)
    }
}

private struct CrossPathSupportView: View {

    var privacyRequest = false

    @Environment(\.openURL)
    private var openURL

    @State private var failed = false

    private var subject: String {
        privacyRequest
            ? "CrossPath Privacy"
            : "CrossPath Support"
    }

    var body: some View {
        Form {
            Section {
                Link(destination: AppConfiguration.supportURL) {
                    Label("Support website", systemImage: "safari")
                }
            }
            Section {
                Text(AppConfiguration.supportEmail)
                    .textSelection(.enabled)

                Button("Open email draft") {
                    openEmailDraft()
                }

                ShareLink(item: AppConfiguration.supportEmail) {
                    Label(
                        "Share support address",
                        systemImage: "square.and.arrow.up"
                    )
                }
            } header: {
                Text("Email")
            } footer: {
                Text(
                    "Send the email yourself. No profile information "
                    + "is attached automatically. Avoid including "
                    + "passwords or unnecessary personal information."
                )
            }
        }
        .navigationTitle(
            privacyRequest
                ? "Privacy Requests"
                : "Contact Support"
        )
        .alert("Unable to open email", isPresented: $failed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(
                "Copy the address above and use your preferred email service."
            )
        }
    }

    private func openEmailDraft() {
        var components = URLComponents()

        components.scheme = "mailto"
        components.path = AppConfiguration.supportEmail
        components.queryItems = [
            URLQueryItem(name: "subject", value: subject)
        ]

        guard let url = components.url else {
            failed = true
            return
        }

        openURL(url) { accepted in
            failed = !accepted
        }
    }
}

private struct CrossPathAboutView: View {
    var body: some View {
        Form {
            Section {
                Image("CrossPathLogo").resizable().scaledToFit().frame(width: 96, height: 96).accessibilityHidden(true)
                Text("Discover people. Create opportunities.")
                Link("CrossPath website", destination: AppConfiguration.crossPathURL)
                Link("Kanova website", destination: AppConfiguration.websiteURL)
                LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown")
                LabeledContent("Build", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "Unknown")
            }
        }.navigationTitle("About CrossPath")
    }
}
