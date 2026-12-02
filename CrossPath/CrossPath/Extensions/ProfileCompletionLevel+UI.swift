//
//  ProfileCompletionLevel+UI.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

extension ProfileCompletionLevel {

    var color: Color {
        switch self {

        case .gettingStarted:
            .red

        case .gettingThere:
            .orange

        case .good:
            .blue

        case .excellent:
            .teal

        case .complete:
            .green
        }
    }
}
