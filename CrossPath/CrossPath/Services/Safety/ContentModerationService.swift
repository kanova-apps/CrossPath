import Foundation

/// Local baseline filter, not a comprehensive moderation system.
nonisolated enum ContentModerationService {
    private static let prohibitedPhrases = [
        "kill yourself", "go kill yourself", "i will kill you",
        "i will rape you", "send me nudes", "child pornography",
        "fuck you", "motherfucker", "piece of shit"
    ]

    static func allows(_ text: String) -> Bool {
        let normalized = text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
        let cleaned = String(String.UnicodeScalarView(normalized.unicodeScalars.filter { $0.properties.generalCategory != .format }))
        let words = cleaned.split { !$0.isLetter && !$0.isNumber }
        let canonical = " " + words.joined(separator: " ") + " "
        return !prohibitedPhrases.contains { canonical.contains(" " + $0 + " ") }
    }

    static func allowsProfile(_ profile: UserProfile) -> Bool {
        ([profile.name, profile.profession, profile.bio] + profile.interests).allSatisfy { allows($0) }
    }
}

nonisolated enum ContentModerationError: LocalizedError {
    case objectionableContent
    var errorDescription: String? {
        "This content may violate our community guidelines. Please revise it before continuing."
    }
}
