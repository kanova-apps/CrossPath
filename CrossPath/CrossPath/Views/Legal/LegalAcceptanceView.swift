import SwiftUI

struct LegalAcceptanceView: View {
    let onAccept: () -> Void

    @State private var agreed = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    welcomeHeader
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                }
                informationSection
                policiesSection
                if dynamicTypeSize.isAccessibilitySize {
                    Section { acceptanceContent }
                }
            }
            .formStyle(.grouped)
            .listSectionSpacing(12)
            .contentMargins(.top, 8, for: .scrollContent)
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
    var welcomeHeader: some View {
        VStack(spacing: 8) {
            Image(systemName: "shield.checkered")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: 60, height: 60)
                .background(Color.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 18))
                .accessibilityHidden(true)
            Text("Welcome to CrossPath")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            Text("Meaningful connections. On your terms.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }

    var informationSection: some View {
        Section {
            informationRow(
                title: "Your privacy matters",
                message: "Control your visibility and what you share. Nearby discovery uses Bluetooth.",
                systemImage: "lock.shield"
            )
            informationRow(
                title: "Connect responsibly",
                message: "Respect others, protect personal information and follow our guidelines. Block or report inappropriate behaviour.",
                systemImage: "person.badge.shield.checkmark"
            )
            if NetworkingBuildConfiguration.experimentalDiscoveryEnabled {
                informationRow(
                    title: testingSectionTitle,
                    message: "Development cloud services may store optional accounts, profiles, messages and approximate location data. Use test information only. Location and local network access are optional.",
                    systemImage: "testtube.2"
                )
            } else if NetworkingBuildConfiguration.cloudNetworkingEnabled {
                informationRow(
                    title: "Optional online networking",
                    message: "Accounts, profile syncing and location discovery are optional. Cloud messages and enabled profile and location information may be stored online.",
                    systemImage: "location.circle"
                )
            }
        } footer: {
            Text("Safety reports may create a pseudonymous account and send report details and identifiers online.")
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
            NavigationLink {
                LegalTextView(title: "Terms of Use", content: CrossPathLegalText.terms, websiteURL: AppConfiguration.termsOfUseURL)
            } label: {
                policyLabel("Terms of Use", systemImage: "doc.text")
            }
            NavigationLink {
                LegalTextView(title: "Privacy Policy", content: CrossPathLegalText.privacy, websiteURL: AppConfiguration.privacyPolicyURL)
            } label: {
                policyLabel("Privacy Policy", systemImage: "lock.shield")
            }
            NavigationLink {
                LegalTextView(title: "Community Guidelines", content: CrossPathLegalText.guidelines, websiteURL: AppConfiguration.communityGuidelinesURL)
            } label: {
                policyLabel("Community Guidelines", systemImage: "person.2")
            }
        }
    }

    var acceptanceSection: some View {
        VStack(spacing: 0) {
            Divider()
            acceptanceContent
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
        }
        .background(Color(uiColor: .systemBackground))
    }

    var acceptanceContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: $agreed) {
                Text("I agree to the Terms of Use and Community Guidelines and acknowledge the Privacy Policy.")
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .toggleStyle(LegalCheckboxStyle())

            Button {
                guard agreed else { return }
                onAccept()
            } label: {
                Text("Agree & Continue")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .foregroundStyle(agreed ? Color.white : Color.secondary)
                    .background(agreed ? Color.accentColor : Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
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
    func informationRow(title: String, message: String, systemImage: String) -> some View {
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

    func policyLabel(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .foregroundStyle(Color.accentColor)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(title)
        }
    }
}

private struct LegalCheckboxStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: configuration.isOn ? "checkmark.square.fill" : "square")
                    .font(.title2)
                    .foregroundStyle(configuration.isOn ? Color.accentColor : Color.secondary)
                    .accessibilityHidden(true)
                configuration.label
                    .foregroundStyle(Color.primary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(configuration.isOn ? "Checked" : "Unchecked")
        .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
    }
}

