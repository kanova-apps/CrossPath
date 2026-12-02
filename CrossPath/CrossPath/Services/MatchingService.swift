//
//  MatchingService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct MatchingService {

    // MARK: - Weights

    private enum Weight {
        static let interests = 0.45
        static let intents = 0.30
        static let profession = 0.15
        static let biography = 0.10
    }

    // MARK: - Public API

    static func matchScore(
        between currentUser: UserProfile,
        and nearbyUser: UserProfile
    ) -> Int {
        match(
            between: currentUser,
            and: nearbyUser
        ).score
    }
    
    func calculateMatch(
        currentUser: UserProfile,
        nearbyUser: UserProfile
    ) -> Int {
        Self.match(
            between: currentUser,
            and: nearbyUser
        ).score
    }

    func commonInterests(
        _ currentUser: UserProfile,
        _ nearbyUser: UserProfile
    ) -> [String] {
        Self.findSharedInterests(
            currentUser.interests,
            nearbyUser.interests
        )
    }

    func matchResult(
        currentUser: UserProfile,
        nearbyUser: UserProfile
    ) -> MatchResult {
        Self.match(
            between: currentUser,
            and: nearbyUser
        )
    }

    static func match(
        between currentUser: UserProfile,
        and nearbyUser: UserProfile
    ) -> MatchResult {

        let currentInterests = normalizedInterests(
            currentUser.interests
        )

        let nearbyInterests = normalizedInterests(
            nearbyUser.interests
        )

        let currentIntents = Set(currentUser.intents)
        let nearbyIntents = Set(nearbyUser.intents)

        let currentProfession = tokens(
            from: currentUser.profession
        )

        let nearbyProfession = tokens(
            from: nearbyUser.profession
        )

        let currentBiography = tokens(
            from: currentUser.bio
        )

        let nearbyBiography = tokens(
            from: nearbyUser.bio
        )

        // Calculate individual scores

        let interestScore = similarity(
            currentInterests,
            nearbyInterests
        )

        let intentScore = similarity(
            currentIntents,
            nearbyIntents
        )

        let professionScore = similarity(
            currentProfession,
            nearbyProfession
        )

        let biographyScore = similarity(
            currentBiography,
            nearbyBiography
        )

        // Calculate weighted score

        let weightedScore =
            interestScore * Weight.interests +
            intentScore * Weight.intents +
            professionScore * Weight.profession +
            biographyScore * Weight.biography

        let score = Int(
            (weightedScore * 100).rounded()
        )

        // Shared interests

        let sharedInterests = findSharedInterests(
            currentUser.interests,
            nearbyUser.interests
        )

        // Shared connection intents

        let sharedIntents = currentUser.intents.filter {
            nearbyIntents.contains($0)
        }

        // Match explanations

        let reasons = generateReasons(
            sharedInterests: sharedInterests,
            sharedIntents: sharedIntents,
            professionScore: professionScore,
            biographyScore: biographyScore
        )

        return MatchResult(
            score: min(max(score, 0), 100),
            interestScore: interestScore,
            intentScore: intentScore,
            professionScore: professionScore,
            biographyScore: biographyScore,
            sharedInterests: sharedInterests,
            sharedIntents: sharedIntents,
            reasons: reasons
        )
    }

    // MARK: - Similarity

    private static func similarity<T: Hashable>(
        _ first: Set<T>,
        _ second: Set<T>
    ) -> Double {

        guard !first.isEmpty,
              !second.isEmpty else {
            return 0
        }

        let intersection = first.intersection(second)
        let union = first.union(second)

        return Double(intersection.count) /
               Double(union.count)
    }

    // MARK: - Shared Interests

    private static func findSharedInterests(
        _ first: [String],
        _ second: [String]
    ) -> [String] {

        let secondSet = normalizedInterests(second)

        var seen = Set<String>()

        return first.compactMap { interest in
            let normalized = canonicalInterest(interest)

            guard !normalized.isEmpty,
                  secondSet.contains(normalized),
                  seen.insert(normalized).inserted else {
                return nil
            }

            return interest.trimmingCharacters(
                in: .whitespacesAndNewlines
            )
        }
    }

    private static func normalizedInterests(
        _ interests: [String]
    ) -> Set<String> {

        Set(
            interests
                .map { canonicalInterest($0) }
                .filter { !$0.isEmpty }
        )
    }

    // MARK: - Text Normalization

    private static func normalize(
        _ text: String
    ) -> String {

        text
            .folding(
                options: [
                    .caseInsensitive,
                    .diacriticInsensitive
                ],
                locale: Locale(identifier: "en_US_POSIX")
            )
            .lowercased()
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    // MARK: - Interest Aliases

    private static let aliases: [String: String] = [

        "ai": "artificial intelligence",

        "ml": "machine learning",

        "dl": "deep learning",

        "nlp": "natural language processing",

        "ui": "user interface",

        "ux": "user experience",

        "ios development": "ios",

        "iphone development": "ios",

        "android development": "android",

        "web development": "web",

        "startups": "startup",

        "entrepreneurship": "startup",

        "photographs": "photography",

        "travelling": "travel",

        "traveling": "travel",

        "fitness training": "fitness"
    ]

    private static func canonicalInterest(
        _ interest: String
    ) -> String {

        let normalized = normalize(interest)

        return aliases[normalized] ?? normalized
    }

    // MARK: - Text Tokenization

    private static func tokens(
        from text: String
    ) -> Set<String> {

        let normalized = normalize(text)

        let words = normalized
            .components(
                separatedBy: CharacterSet.alphanumerics.inverted
            )
            .filter {
                $0.count > 1 &&
                !stopWords.contains($0)
            }

        return Set(words)
    }

    private static let stopWords: Set<String> = [
        "a", "an", "the",
        "is", "am", "are",
        "was", "were",
        "and", "or", "but",
        "in", "on", "at",
        "to", "for", "of",
        "with", "from",
        "my", "me", "you",
        "your", "we", "our",
        "this", "that",
        "have", "has",
        "as", "be",
        "about", "very",
        "also", "currently",
        "working", "work",
        "interested", "looking"
    ]

    // MARK: - Match Reasons

    private static func generateReasons(
        sharedInterests: [String],
        sharedIntents: [ConnectionIntent],
        professionScore: Double,
        biographyScore: Double
    ) -> [String] {

        var reasons: [String] = []

        if !sharedInterests.isEmpty {
            let interests = sharedInterests
                .prefix(4)
                .joined(separator: ", ")

            reasons.append(
                "You share interests in \(interests)."
            )
        }

        if !sharedIntents.isEmpty {
            let intents = sharedIntents
                .map(\.title)
                .joined(separator: ", ")

            reasons.append(
                "You are both looking for \(intents)."
            )
        }

        if professionScore >= 0.5 {
            reasons.append(
                "You have similar professional backgrounds."
            )
        }

        if biographyScore >= 0.25 {
            reasons.append(
                "Your profiles share common topics."
            )
        }

        if reasons.isEmpty {
            reasons.append(
                "Explore this profile to discover potential connections."
            )
        }

        return reasons
    }
}


//import Foundation
//
//struct MatchingService {
//
//    func calculateMatch(
//        currentUser: UserProfile,
//        nearbyUser: UserProfile
//    ) -> Int {
//
//        let currentInterests = normalized(currentUser.interests)
//        let nearbyInterests = normalized(nearbyUser.interests)
//
//        let sharedInterests = currentInterests.intersection(
//            nearbyInterests
//        )
//
//        let allInterests = currentInterests.union(
//            nearbyInterests
//        )
//
//        let interestScore = allInterests.isEmpty
//            ? 0.0
//            : Double(sharedInterests.count)
//                / Double(allInterests.count)
//
//        let currentIntents = Set(currentUser.intents)
//        let nearbyIntents = Set(nearbyUser.intents)
//
//        let sharedIntents = currentIntents.intersection(
//            nearbyIntents
//        )
//
//        let allIntents = currentIntents.union(
//            nearbyIntents
//        )
//
//        let intentScore = allIntents.isEmpty
//            ? 0.0
//            : Double(sharedIntents.count)
//                / Double(allIntents.count)
//
//        let professionScore =
//            !currentUser.profession.isEmpty &&
//            currentUser.profession.caseInsensitiveCompare(
//                nearbyUser.profession
//            ) == .orderedSame
//            ? 1.0
//            : 0.0
//
//        let score =
//            interestScore * 0.50 +
//            intentScore * 0.35 +
//            professionScore * 0.15
//
//        return Int((score * 100).rounded())
//    }
//
//    func commonInterests(
//        _ first: UserProfile,
//        _ second: UserProfile
//    ) -> [String] {
//
//        normalized(first.interests)
//            .intersection(normalized(second.interests))
//            .sorted()
//    }
//
//    private func normalized(
//        _ values: [String]
//    ) -> Set<String> {
//
//        Set(
//            values
//                .map {
//                    $0.trimmingCharacters(
//                        in: .whitespacesAndNewlines
//                    )
//                    .lowercased()
//                }
//                .filter { !$0.isEmpty }
//        )
//    }
//}
