import Foundation

/// Local baseline filter, not a comprehensive moderation system.
nonisolated enum ContentModerationService {
    private static let prohibitedPhrases = [
        "kill yourself", "go kill yourself", "i will kill you",
        "i will rape you", "send me nudes", "child pornography",
        "fuck you", "motherfucker", "piece of shit",
        "you should kill yourself", "i will hurt you", "i will murder you",
        "i will find and kill you", "send nude photos", "send naked pictures",
        "send me naked pictures", "send me your password",
        "send me your verification code", "give me your bank password", "send me your otp",
        "give me your verification code", "i will stalk you",
        "i will beat you up", "send me explicit pictures"
    ]

    static func allows(_ text: String) -> Bool {
        let normalized = text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
        let cleaned = String(String.UnicodeScalarView(normalized.unicodeScalars.filter { $0.properties.generalCategory != .format }))
        let words = cleaned.split { !$0.isLetter && !$0.isNumber }
        let canonical = " " + words.joined(separator: " ") + " "
        // Match common digit substitutions without changing the original content.
        let substitutions: [Character: Character] = ["0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t"]
        let folded = String(canonical.map { substitutions[$0] ?? $0 })
        // Match complete words or phrases, not substrings of innocent words.
        return !prohibitedPhrases.contains { phrase in
            let pattern = " " + phrase + " "
            return canonical.contains(pattern) || folded.contains(pattern)
        }
    }

    /// Hide newly disallowed historical messages without destroying stored evidence.
    static func displayText(_ text: String) -> String {
        allows(text) ? text : "Message hidden by safety filter."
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
