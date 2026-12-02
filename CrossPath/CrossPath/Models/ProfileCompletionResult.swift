//
//  ProfileCompletionResult.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct ProfileCompletionResult:
    Equatable,
    Sendable {

    let completedItems: [ProfileCompletionItem]

    let missingItems: [ProfileCompletionItem]

    var score: Int {
        completedItems.reduce(0) {
            $0 + $1.weight
        }
    }

    var progress: Double {
        Double(score) / 100
    }

    var level: ProfileCompletionLevel {
        ProfileCompletionLevel(score: score)
    }

    var isComplete: Bool {
        missingItems.isEmpty
    }

    var nextSuggestion: ProfileCompletionItem? {
        missingItems.max {
            $0.weight < $1.weight
        }
    }
}
