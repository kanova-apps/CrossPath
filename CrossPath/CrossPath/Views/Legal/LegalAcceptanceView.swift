import SwiftUI

struct LegalAcceptanceView: View {

    let onAccept: () -> Void

    @State private var agreed = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationStack {
            Form {
                welcomeSection

                if NetworkingBuildConfiguration.experimentalDiscoveryEnabled {
                    betaSection
                } else if NetworkingBuildConfiguration.cloudNetworkingEnabled {
                    Section {
                        informationRow(title: "Optional online networking", message: "Cloud accounts, profile synchronization and location discovery are optional. Cloud messages and enabled profile and location information may be stored online.", systemImage: "location.circle")
                    }
                }

                policiesSection

                if dynamicTypeSize.isAccessibilitySize {
                    Section {
                        acceptanceContent
                    }
                }
            }
            .formStyle(.grouped)
            .listSectionSpacing(12)
            .contentMargins(.top, 12, for: .scrollContent)
            .navigationTitle("Before you get started")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !dynamicTypeSize.isAccessibilitySize {
                    acceptanceSection
                }
            }
        }
    }
}

// MARK: - Sections

private extension LegalAcceptanceView {

    var welcomeSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Label(
                    "Welcome to CrossPath",
                    systemImage: "shield.checkered"
                )
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)

                Text("Discover meaningful connections on your terms.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)

            informationRow(
                title: "Your privacy matters",
                message: """
                Control your visibility and shared information. \
                Nearby discovery uses Bluetooth. Safety reports \
                may create a pseudonymous account and send \
                report details and identifiers online.
                """,
                systemImage: "lock.shield"
            )

            informationRow(
                title: "Connect responsibly",
                message: """
                Respect others, protect personal information \
                and follow our community guidelines. You can \
                block or report inappropriate behaviour.
                """,
                systemImage: "person.badge.shield.checkmark"
            )
        }
    }

    var betaSection: some View {
        Section {
            informationRow(
                title: testingSectionTitle,
                message: """
                This build uses development cloud services. \
                Optional accounts, profiles, messages and \
                approximate location data may be stored online. \
                Use test information only. Location and local \
                network access are optional.
                """,
                systemImage: "testtube.2"
            )
        }
    }

    var testingSectionTitle: String {
        #if DEBUG
        return "Development testing"
        #elseif CROSSPATH_BETA
        return "Beta testing"
        #else
        return "Testing"
        #endif
    }

    var policiesSection: some View {
        Section("Review our policies") {
            NavigationLink("Terms of Use") {
                LegalTextView(
                    title: "Terms of Use",
                    content: CrossPathLegalText.terms,
                    websiteURL: AppConfiguration.termsOfUseURL
                )
            }

            NavigationLink("Privacy Policy") {
                LegalTextView(
                    title: "Privacy Policy",
                    content: CrossPathLegalText.privacy,
                    websiteURL: AppConfiguration.privacyPolicyURL
                )
            }

            NavigationLink("Community Guidelines") {
                LegalTextView(
                    title: "Community Guidelines",
                    content: CrossPathLegalText.guidelines,
                    websiteURL: AppConfiguration.communityGuidelinesURL
                )
            }
        }
    }

    var acceptanceSection: some View {
        VStack(spacing: 0) {
            Divider()

            acceptanceContent
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
        }
        .background(.regularMaterial)
    }

    var acceptanceContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: $agreed) {
                Text(
                    """
                    I agree to the Terms of Use and Community \
                    Guidelines and acknowledge the Privacy Policy.
                    """
                )
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            }
            .tint(Color.accentColor)

            Button {
                guard agreed else { return }
                onAccept()
            } label: {
                Text("Agree & Continue")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(Color.accentColor)
            .disabled(!agreed)

            Text("Your acceptance is stored on this device.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
        }
    }
}

// MARK: - Components

private extension LegalAcceptanceView {

    func informationRow(
        title: String,
        message: String,
        systemImage: String
    ) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(Color.accentColor)
                .frame(width: 26)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)

                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 2)
    }
}
