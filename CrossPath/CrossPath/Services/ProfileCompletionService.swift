//
//  ProfileCompletionService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct ProfileCompletionService {

    // MARK: - Configuration

    private enum Configuration {
        static let minimumBiographyLength = 30
        static let minimumInterests = 3
    }

    // MARK: - Public API

    func evaluate(
        _ profile: UserProfile
    ) -> ProfileCompletionResult {

        let completedItems =
            ProfileCompletionItem.allCases.filter {
                isCompleted($0, profile: profile)
            }

        let missingItems =
            ProfileCompletionItem.allCases.filter {
                !completedItems.contains($0)
            }

        return ProfileCompletionResult(
            completedItems: completedItems,
            missingItems: missingItems
        )
    }

    // MARK: - Validation

    private func isCompleted(
        _ item: ProfileCompletionItem,
        profile: UserProfile
    ) -> Bool {

        switch item {

        case .name:

            return !trimmed(profile.name).isEmpty

        case .profession:

            return !trimmed(profile.profession).isEmpty

        case .biography:

            return trimmed(profile.bio).count >=
                Configuration.minimumBiographyLength

        case .interests:

            return uniqueInterests(
                profile.interests
            ).count >= Configuration.minimumInterests

        case .connectionIntents:

            return !profile.intents.isEmpty

        case .availability:

            return profile.availability != nil
        }
    }

    // MARK: - Helpers

    private func trimmed(
        _ value: String
    ) -> String {

        value.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
    }

    private func uniqueInterests(
        _ interests: [String]
    ) -> Set<String> {

        Set(
            interests
                .map {
                    trimmed($0)
                        .folding(
                            options: [
                                .caseInsensitive,
                                .diacriticInsensitive
                            ],
                            locale: Locale(
                                identifier: "en_US_POSIX"
                            )
                        )
                        .lowercased()
                }
                .filter { !$0.isEmpty }
        )
    }
}
