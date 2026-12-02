//
//  MatchResult.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//


import Foundation

nonisolated struct MatchResult: Equatable, Sendable {

    let score: Int

    let interestScore: Double
    let intentScore: Double
    let professionScore: Double
    let biographyScore: Double

    let sharedInterests: [String]
    let sharedIntents: [ConnectionIntent]

    let reasons: [String]

    var level: MatchLevel {
        MatchLevel(score: score)
    }
}
