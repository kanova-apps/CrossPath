import SwiftUI
import UIKit

struct CrossPathCard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CrossPathTheme.Spacing.lg)
            .background(CrossPathTheme.surface, in: RoundedRectangle(cornerRadius: CrossPathTheme.Radius.card))
            .overlay {
                RoundedRectangle(cornerRadius: CrossPathTheme.Radius.card)
                    .strokeBorder(CrossPathTheme.separator.opacity(0.35), lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
}

struct CrossPathSectionHeader: View {
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: CrossPathTheme.Spacing.xs) {
            Text(title).font(CrossPathTheme.Typography.sectionTitle)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct CrossPathPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .padding(.horizontal, CrossPathTheme.Spacing.lg)
            .padding(.vertical, CrossPathTheme.Spacing.md)
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(Color(uiColor: UIColor { traits in
                traits.userInterfaceStyle == .dark ? .black : .white
            }))
            .background(CrossPathTheme.accent, in: RoundedRectangle(cornerRadius: CrossPathTheme.Radius.card))
            .opacity(!isEnabled ? 0.45 : configuration.isPressed ? 0.78 : 1)
    }
}

struct CrossPathEmptyState: View {
    let title: String
    let systemImage: String
    let message: String

    var body: some View {
        ContentUnavailableView(title, systemImage: systemImage, description: Text(message))
    }
}

#Preview("Design system") {
    ScrollView {
        VStack(spacing: CrossPathTheme.Spacing.lg) {
            CrossPathSectionHeader(title: "Discover", subtitle: "Find people nearby")
            CrossPathCard {
                VStack(alignment: .leading, spacing: CrossPathTheme.Spacing.sm) {
                    Label("Nearby connection", systemImage: "person.2")
                        .font(.headline)
                    Text("Shared interests and goals").foregroundStyle(.secondary)
                    Button("Start discovery") {}.buttonStyle(CrossPathPrimaryButtonStyle())
                }
            }
            CrossPathEmptyState(title: "No people nearby", systemImage: "dot.radiowaves.left.and.right", message: "Start discovery to find nearby profiles.")
        }
        .padding(CrossPathTheme.Spacing.lg)
    }
    .background(CrossPathTheme.background)
    .tint(CrossPathTheme.accent)
}
