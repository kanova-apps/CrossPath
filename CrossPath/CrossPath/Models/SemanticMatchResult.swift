//
//  SemanticMatchResult.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct SemanticMatchResult: Equatable, Sendable {

    let interestScore: Double

    let professionScore: Double

    let biographyScore: Double

    let overallScore: Double

    var score: Int {

        Int((overallScore * 100).rounded())
    }

    static let zero = SemanticMatchResult(
        interestScore: 0,
        professionScore: 0,
        biographyScore: 0,
        overallScore: 0
    )
}
