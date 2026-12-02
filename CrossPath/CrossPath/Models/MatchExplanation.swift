//
//  MatchExplanation.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct MatchExplanation:
    Identifiable,
    Equatable,
    Sendable {

    let type: MatchExplanationType

    let message: String

    let strength: Double

    var id: String {

        "\(type.rawValue):\(message)"
    }

    var title: String {

        type.title
    }

    var icon: String {

        type.icon
    }

    var priority: Int {

        type.priority
    }
}
