//
//  MatchLevel+UI.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

extension MatchLevel {

    var color: Color {

        switch self {

        case .excellent:
            return .green

        case .strong:
            return .teal

        case .good:
            return .blue

        case .moderate:
            return .orange

        case .low:
            return .secondary
        }
    }
}
