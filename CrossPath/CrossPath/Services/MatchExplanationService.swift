//
//  MatchExplanationService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct MatchExplanationService: Sendable {

    // MARK: - Configuration

    private enum Configuration {

        static let minimumSemanticStrength = 0.70

        static let maximumExplanations = 5

        static let maximumDisplayedInterests = 3
    }

    // MARK: - Generate

    func explain(
        _ result: HybridMatchResult
    ) -> MatchExplanationResult {

        var explanations: [MatchExplanation] = []

        appendSharedInterests(
            result,
            to: &explanations
        )

        appendSharedIntents(
            result,
            to: &explanations
        )

        appendSemanticExplanations(
            result,
            to: &explanations
        )

        appendComplementaryExplanations(
            result,
            to: &explanations
        )

        if explanations.isEmpty {

            explanations.append(
                MatchExplanation(
                    type: .general,
                    message: "Discover more about this person's interests and connection goals.",
                    strength: 0
                )
            )
        }

        let sortedExplanations = explanations.sorted {

            if $0.priority != $1.priority {

                return $0.priority > $1.priority
            }

            if $0.strength != $1.strength {

                return $0.strength > $1.strength
            }

            return $0.id < $1.id
        }

        let finalExplanations = Array(
            sortedExplanations.prefix(
                Configuration.maximumExplanations
            )
        )

        return MatchExplanationResult(
            explanations: finalExplanations,
            conversationStarter: conversationStarter(
                for: result
            )
        )
    }

    // MARK: - Shared Interests

    private func appendSharedInterests(
        _ result: HybridMatchResult,
        to explanations: inout [MatchExplanation]
    ) {

        guard !result.sharedInterests.isEmpty else {
            return
        }

        let interests = result.sharedInterests
            .prefix(
                Configuration.maximumDisplayedInterests
            )
            .joined(separator: ", ")

        let remainingCount =
            result.sharedInterests.count -
            Configuration.maximumDisplayedInterests

        let message: String

        if remainingCount > 0 {

            message =
                "You share interests in \(interests) and \(remainingCount) more."

        } else {

            message =
                "You share interests in \(interests)."
        }

        explanations.append(
            MatchExplanation(
                type: .sharedInterests,
                message: message,
                strength: result.ruleBasedResult.interestScore
            )
        )
    }

    // MARK: - Shared Intents

    private func appendSharedIntents(
        _ result: HybridMatchResult,
        to explanations: inout [MatchExplanation]
    ) {

        guard !result.sharedIntents.isEmpty else {
            return
        }

        let intents = result.sharedIntents
            .map(\.title)
            .sorted()
            .joined(separator: ", ")

        explanations.append(
            MatchExplanation(
                type: .sharedIntents,
                message: "You share connection goals: \(intents).",
                strength: result.ruleBasedResult.intentScore
            )
        )
    }

    // MARK: - Semantic Explanations

    private func appendSemanticExplanations(
        _ result: HybridMatchResult,
        to explanations: inout [MatchExplanation]
    ) {

        let semantic = result.semanticResult

        if semantic.interestScore >=
            Configuration.minimumSemanticStrength,
           result.sharedInterests.isEmpty {

            explanations.append(
                MatchExplanation(
                    type: .semanticInterests,
                    message: "Your interests appear to be related, even though they use different words.",
                    strength: semantic.interestScore
                )
            )
        }

        if semantic.professionScore >=
            Configuration.minimumSemanticStrength {

            explanations.append(
                MatchExplanation(
                    type: .semanticProfession,
                    message: "Your professional backgrounds appear to have related areas of expertise.",
                    strength: semantic.professionScore
                )
            )
        }

        if semantic.biographyScore >=
            Configuration.minimumSemanticStrength {

            explanations.append(
                MatchExplanation(
                    type: .semanticBiography,
                    message: "Your profile descriptions suggest similar interests or experiences.",
                    strength: semantic.biographyScore
                )
            )
        }
    }

    // MARK: - Complementary Explanations

    private func appendComplementaryExplanations(
        _ result: HybridMatchResult,
        to explanations: inout [MatchExplanation]
    ) {

        guard result.hasOpportunity else {
            return
        }

        for opportunity in Set(result.opportunities).sorted() {

            explanations.append(
                MatchExplanation(
                    type: .complementaryRoles,
                    message: opportunity,
                    strength: result.complementaryResult.score
                )
            )
        }
    }

    // MARK: - Conversation Starter

    private func conversationStarter(
        for result: HybridMatchResult
    ) -> String? {

        if result.hasOpportunity {

            return opportunityConversationStarter(
                result.complementaryResult
            )
        }

        if let interest = result.sharedInterests.first {

            return "What got you interested in \(interest)?"
        }

        if result.sharedIntents.contains(.startup) {

            return "What kind of startup projects are you currently interested in?"
        }

        if result.sharedIntents.contains(.professional) {

            return "What kind of projects are you working on these days?"
        }

        if result.sharedIntents.contains(.study) {

            return "What are you currently learning or studying?"
        }

        if result.sharedIntents.contains(.travel) {

            return "What is your favourite place you have travelled to?"
        }

        if result.sharedIntents.contains(.sports) {

            return "What sports or activities do you enjoy?"
        }

        if result.sharedIntents.contains(.community) {

            return "What community activities are you interested in?"
        }

        if result.sharedIntents.contains(.friendship) {

            return "What do you enjoy doing in your free time?"
        }

        if result.semanticResult.professionScore >=
            Configuration.minimumSemanticStrength {

            return "How did you get started in your profession?"
        }

        return nil
    }

    // MARK: - Opportunity Conversation Starter

    private func opportunityConversationStarter(
        _ result: ComplementaryMatchResult
    ) -> String {

        let roles: Set<ProfessionalRole> = [
            result.currentUserRole,
            result.nearbyUserRole
        ]

        if roles.contains(.founder),
           roles.contains(.investor) {

            return "What kinds of startup ideas or industries interest you?"
        }

        if roles.contains(.founder) {

            return "What kind of startup projects are you currently interested in?"
        }

        if roles.contains(.student),
           roles.contains(.mentor) {

            return "What skills or career areas would you like to explore?"
        }

        if roles.contains(.student),
           roles.contains(.educator) {

            return "What topics are you interested in learning or teaching?"
        }

        if roles.contains(.researcher) {

            return "What research topics are you currently exploring?"
        }

        if roles.contains(.designer),
           roles.contains(.engineer) {

            return "Have you worked on any interesting product ideas recently?"
        }

        if roles.contains(.photographer) {

            return "What kind of creative projects do you enjoy working on?"
        }

        return "What kind of projects would you be interested in collaborating on?"
    }
}
