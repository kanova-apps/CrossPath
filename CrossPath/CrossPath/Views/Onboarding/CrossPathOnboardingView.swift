import SwiftUI

struct CrossPathOnboardingView: View {

    let onFinish: () -> Void

    @State private var page = 0
    @State private var movingForward = true

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    private struct Page {
        let symbol: String
        let title: String
        let detail: String
    }

    private var pages: [Page] {
        var items = [
        Page(
            symbol: "dot.radiowaves.left.and.right",
            title: "Discover people. Create opportunities.",
            detail: "Meet nearby people with shared interests and complementary goals. No manual account registration is required for local networking."
        ),
        Page(
            symbol: "person.2",
            title: "Make meaningful connections",
            detail: "Use Bluetooth discovery to find compatible profiles and send connection requests. Accepted connections can exchange private Bluetooth messages when compatible devices are in range."
        ),
        Page(
            symbol: "shield.lefthalf.filled",
            title: "Your privacy comes first",
            detail: "Your profile is stored locally and selected information is shared with nearby participants during discovery. You control when discovery starts. Online safety reporting requires internet access and may create a pseudonymous reporting account."
        ),
        Page(
            symbol: "hand.raised.fill",
            title: "Connect safely",
            detail: "Respect others and follow our Community Guidelines. Block unwanted contacts or report inappropriate behavior. Reports and related identifiers may be sent to our safety service. Visit the Safety Center for support and personal data controls."
        ),
        Page(
            symbol: "person.crop.circle.badge.plus",
            title: "Tell people about yourself",
            detail: "Add your name, interests and networking goals. Review your sharing preferences before starting discovery. Bluetooth access supports nearby networking; camera access is used for QR scanning."
        )
        ]
        if NetworkingBuildConfiguration.experimentalDiscoveryEnabled {
            items.insert(Page(symbol: "location.circle", title: "Explore Beta networking", detail: "Optional Wi-Fi discovery uses your local network. Cloud accounts require email registration. Location discovery sends rounded coordinates to the development server only when enabled. Cloud profiles and messages are stored online. Supported devices can use Nearby Interaction and NFC reading. Use test data only."), at: 2)
        }
        else if NetworkingBuildConfiguration.cloudNetworkingEnabled {
            items.insert(Page(symbol: "location.circle", title: "Discover your way", detail: "Use optional Wi-Fi or location discovery to meet nearby people. Online networking requires an email account. When enabled, location discovery sends rounded coordinates to the server. Cloud profiles and messages may be stored online. You control whether to enable these features."), at: 2)
        }
        return items
    }

    private var isLastPage: Bool {
        page == pages.count - 1
    }

    var body: some View {
        VStack(spacing: CrossPathTheme.Spacing.lg) {

            header

            pageContent

            progressIndicator

            navigationButtons
        }
        .padding(CrossPathTheme.Spacing.xl)
        .background(CrossPathTheme.background)
        .tint(CrossPathTheme.accent)
    }
}

// MARK: - Header

private extension CrossPathOnboardingView {

    var header: some View {
        HStack {
            Text("CrossPath")
                .font(.headline)

            Spacer()

            Button("Skip", action: onFinish)
                .frame(minWidth: 44, minHeight: 44)
        }
    }
}

// MARK: - Page Content

private extension CrossPathOnboardingView {

    var pageContent: some View {
        ScrollView {
            VStack(spacing: CrossPathTheme.Spacing.xl) {

                illustration

                ZStack(alignment: .top) {
                    onboardingPage(pages[page])
                        .id(page)
                        .transition(pageTransition)
                }
                .frame(
                    maxWidth: .infinity,
                    alignment: .top
                )
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical)
        }
        .scrollIndicators(.hidden)
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: .top
        )
    }

    private func onboardingPage(_ item: Page) -> some View {
        VStack(spacing: CrossPathTheme.Spacing.xl) {

            Text(item.title)
                .font(CrossPathTheme.Typography.screenTitle)
                .multilineTextAlignment(.center)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)

            Text(item.detail)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 4)
    }
}

// MARK: - Illustration

private extension CrossPathOnboardingView {

    var illustration: some View {
        ZStack {

            RoundedRectangle(
                cornerRadius: CrossPathTheme.Radius.large
            )
            .fill(CrossPathTheme.radarBackground)

            Image(systemName: pages[page].symbol)
                .font(.system(size: 76, weight: .light))
                .foregroundStyle(
                    Color(
                        red: 0.25,
                        green: 0.90,
                        blue: 0.83
                    )
                )
                .id(page)
                .transition(iconTransition)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 184)
        .clipShape(
            RoundedRectangle(
                cornerRadius: CrossPathTheme.Radius.large
            )
        )
        .accessibilityHidden(true)
    }
}

// MARK: - Transitions

private extension CrossPathOnboardingView {

    var pageTransition: AnyTransition {
        guard !reduceMotion else {
            return .identity
        }

        return .asymmetric(
            insertion: .opacity.combined(
                with: .offset(
                    x: movingForward ? 12 : -12
                )
            ),
            removal: .opacity
        )
    }

    var iconTransition: AnyTransition {
        guard !reduceMotion else {
            return .identity
        }

        return .opacity.combined(
            with: .scale(scale: 0.92)
        )
    }
}

// MARK: - Progress Indicator

private extension CrossPathOnboardingView {

    var progressIndicator: some View {
        VStack(spacing: CrossPathTheme.Spacing.sm) {

            Text("Step \(page + 1) of \(pages.count)")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(spacing: 6) {
                ForEach(pages.indices, id: \.self) { index in
                    Capsule()
                        .fill(
                            index == page
                            ? CrossPathTheme.accent
                            : Color.secondary.opacity(0.2)
                        )
                        .frame(
                            width: index == page ? 24 : 8,
                            height: 8
                        )
                }
            }
            .animation(
                reduceMotion
                ? nil
                : .easeInOut(duration: 0.25),
                value: page
            )
            .accessibilityHidden(true)
        }
    }
}

// MARK: - Navigation Buttons

private extension CrossPathOnboardingView {

    var navigationButtons: some View {
        VStack(spacing: CrossPathTheme.Spacing.sm) {

            Button {
                if isLastPage {
                    onFinish()
                } else {
                    navigate(to: page + 1)
                }
            } label: {
                Text(
                    isLastPage
                    ? "Create my profile"
                    : "Continue"
                )
            }
            .buttonStyle(CrossPathPrimaryButtonStyle())

            Button("Back") {
                navigate(to: page - 1)
            }
            .disabled(page == 0)
            .frame(minWidth: 44, minHeight: 44)
        }
    }

    func navigate(to index: Int) {
        guard pages.indices.contains(index),
              index != page else {
            return
        }

        movingForward = index > page

        withAnimation(
            reduceMotion
            ? nil
            : .easeInOut(duration: 0.25)
        ) {
            page = index
        }
    }
}

// MARK: - Preview

#Preview("Light Mode") {
    CrossPathOnboardingView {
        print("Onboarding completed")
    }
    .preferredColorScheme(.light)
}

#Preview("Dark Mode") {
    CrossPathOnboardingView {
        print("Onboarding completed")
    }
    .preferredColorScheme(.dark)
}
