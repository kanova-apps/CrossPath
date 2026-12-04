import SwiftUI

struct LegalAcceptanceView: View {
    let onAccept: () -> Void
    @State private var agreed = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Label("Welcome to CrossPath", systemImage: "shield.checkered")
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text("Please review our policies before using CrossPath. Treat others respectfully and share information responsibly.")
                    Text("Nearby networking uses Bluetooth. Online safety reports may create a pseudonymous account and send report details and identifiers to our safety service. Review the Privacy Policy for data handling and deletion options.")
                        .foregroundStyle(.secondary)
                }
                Section("Review our policies") {
                    NavigationLink("Terms of Use") {
                        LegalTextView(title: "Terms of Use", content: CrossPathLegalText.terms, websiteURL: AppConfiguration.termsOfUseURL)
                    }
                    NavigationLink("Privacy Policy") {
                        LegalTextView(title: "Privacy Policy", content: CrossPathLegalText.privacy, websiteURL: AppConfiguration.privacyPolicyURL)
                    }
                    NavigationLink("Community Guidelines") {
                        LegalTextView(title: "Community Guidelines", content: CrossPathLegalText.guidelines, websiteURL: AppConfiguration.communityGuidelinesURL)
                    }
                }
                Section {
                    Toggle("I agree to the Terms of Use and Community Guidelines and acknowledge the Privacy Policy.", isOn: $agreed)
                    Button("Agree & Continue") {
                        guard agreed else { return }
                        onAccept()
                    }
                    .disabled(!agreed)
                } footer: {
                    Text("You must agree to continue. Acceptance is stored on this device.")
                }
            }
            .navigationTitle("Before you begin")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
