import SwiftUI
import UIKit

// MARK: - CrossPathCard

struct CrossPathCard<Content: View>: View {

    @Environment(\.colorSchemeContrast)
    private var contrast

    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CrossPathTheme.Spacing.lg)
            .background(
                CrossPathTheme.surface,
                in: RoundedRectangle(
                    cornerRadius: CrossPathTheme.Radius.card
                )
            )
            .overlay {
                RoundedRectangle(
                    cornerRadius: CrossPathTheme.Radius.card
                )
                .strokeBorder(
                    CrossPathTheme.separator.opacity(
                        contrast == .increased ? 1 : 0.35
                    ),
                    lineWidth: contrast == .increased ? 2 : 1
                )
                .allowsHitTesting(false)
            }
    }
}

// MARK: - CrossPathSectionHeader

struct CrossPathSectionHeader: View {

    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(
            alignment: .leading,
            spacing: CrossPathTheme.Spacing.xs
        ) {
            Text(title)
                .font(CrossPathTheme.Typography.sectionTitle)
                .accessibilityAddTraits(.isHeader)

            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - CrossPathPrimaryButtonStyle

struct CrossPathPrimaryButtonStyle: ButtonStyle {

    @Environment(\.isEnabled)
    private var isEnabled

    @Environment(\.colorScheme)
    private var colorScheme

    func makeBody(configuration: Configuration) -> some View {

        let foregroundColor: Color =
            colorScheme == .dark ? .black : .white

        let opacity: Double =
            !isEnabled ? 0.45 :
            configuration.isPressed ? 0.78 : 1.0

        return configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .padding(.horizontal, CrossPathTheme.Spacing.lg)
            .padding(.vertical, CrossPathTheme.Spacing.md)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .foregroundStyle(foregroundColor)
            .background {
                RoundedRectangle(
                    cornerRadius: CrossPathTheme.Radius.card
                )
                .fill(CrossPathTheme.accent)
            }
            .opacity(opacity)
    }
}

// MARK: - CrossPathEmptyState

struct CrossPathEmptyState: View {

    let title: String
    let systemImage: String
    let message: String

    var body: some View {
        ContentUnavailableView(
            title,
            systemImage: systemImage,
            description: Text(message)
        )
    }
}

// MARK: - Preview

#Preview("Design system") {
    ScrollView {
        VStack(spacing: CrossPathTheme.Spacing.lg) {

            CrossPathSectionHeader(
                title: "Discover",
                subtitle: "Find people nearby"
            )

            CrossPathCard {
                VStack(
                    alignment: .leading,
                    spacing: CrossPathTheme.Spacing.sm
                ) {
                    Label(
                        "Nearby connection",
                        systemImage: "person.2"
                    )
                    .font(.headline)

                    Text("Shared interests and goals")
                        .foregroundStyle(.secondary)

                    Button("Start discovery") {}
                        .buttonStyle(
                            CrossPathPrimaryButtonStyle()
                        )
                }
            }

            CrossPathEmptyState(
                title: "No people nearby",
                systemImage: "dot.radiowaves.left.and.right",
                message: "Start discovery to find nearby profiles."
            )
        }
        .padding(CrossPathTheme.Spacing.lg)
    }
    .background(CrossPathTheme.background)
    .tint(CrossPathTheme.accent)
}
