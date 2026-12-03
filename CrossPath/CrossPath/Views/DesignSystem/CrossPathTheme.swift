import SwiftUI
import UIKit

/// Semantic tokens shared by CrossPath screens. Native system surfaces adapt
/// to appearance and accessibility settings without forcing a color scheme.
enum CrossPathTheme {
    static let accent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.25, green: 0.90, blue: 0.83, alpha: 1)
            : UIColor(red: 0.00, green: traits.accessibilityContrast == .high ? 0.28 : 0.38, blue: traits.accessibilityContrast == .high ? 0.25 : 0.35, alpha: 1)
    })
    static let radarBackground = Color(red: 0.035, green: 0.07, blue: 0.14)
    static let background = Color(uiColor: .systemGroupedBackground)
    static let surface = Color(uiColor: .secondarySystemGroupedBackground)
    static let primaryText = Color.primary
    static let secondaryText = Color.secondary
    static let separator = Color(uiColor: .separator)

    enum Spacing {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
    }
    enum Radius {
        static let small: CGFloat = 8
        static let card: CGFloat = 16
        static let large: CGFloat = 24
    }
    enum Typography {
        static let screenTitle = Font.largeTitle.weight(.bold)
        static let sectionTitle = Font.title3.weight(.semibold)
        static let headline = Font.headline
        static let body = Font.body
        static let caption = Font.caption
    }
}
