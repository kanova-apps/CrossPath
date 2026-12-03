import SwiftUI

struct CrossPathOnboardingView: View {
    let onFinish: () -> Void
    @State private var page = 0

    private struct Page {
        let symbol: String
        let title: String
        let detail: String
    }

    private let pages = [
        Page(symbol: "dot.radiowaves.left.and.right", title: "Discover people. Create opportunities.", detail: "Meet nearby people with shared interests and complementary goals."),
        Page(symbol: "person.2", title: "Make meaningful connections", detail: "Create a profile, discover compatibility and send connection requests. Accepted connections can exchange private Bluetooth messages in supported builds."),
        Page(symbol: "shield.lefthalf.filled", title: "Your privacy comes first", detail: "Discovery uses Bluetooth when you choose to start it. Review what your profile shares in Privacy & Security. Nearby discovery and chat require compatible devices in range; identity verification is available separately."),
        Page(symbol: "person.crop.circle.badge.plus", title: "Tell people about yourself", detail: "Add your name, interests and networking goals. You can edit your profile and sharing preferences before starting discovery.")
    ]

    var body: some View {
        VStack(spacing: CrossPathTheme.Spacing.lg) {
            HStack {
                Text("CrossPath").font(.headline)
                Spacer()
                Button("Skip", action: onFinish)
            }
            ScrollView {
                VStack(spacing: CrossPathTheme.Spacing.xl) {
                    Image(systemName: pages[page].symbol)
                        .font(.system(size: 76, weight: .light))
                        .foregroundStyle(Color(red: 0.25, green: 0.90, blue: 0.83))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 48)
                        .background(CrossPathTheme.radarBackground, in: RoundedRectangle(cornerRadius: CrossPathTheme.Radius.large))
                        .accessibilityHidden(true)
                    Text(pages[page].title)
                        .font(CrossPathTheme.Typography.screenTitle)
                        .accessibilityAddTraits(.isHeader)
                    Text(pages[page].detail)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical)
            }
            Text("Step \(page + 1) of \(pages.count)")
                .font(.caption)
                .foregroundStyle(.secondary)
            ProgressView(value: Double(page + 1), total: Double(pages.count))
                .accessibilityHidden(true)
            Button {
                if page == pages.count - 1 { onFinish() } else { page += 1 }
            } label: {
                Text(page == pages.count - 1 ? "Create my profile" : "Continue")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            Button("Back") { page -= 1 }
                .disabled(page == 0)
                .frame(minHeight: 44)
        }
        .padding(CrossPathTheme.Spacing.xl)
        .background(CrossPathTheme.background)
    }
}
