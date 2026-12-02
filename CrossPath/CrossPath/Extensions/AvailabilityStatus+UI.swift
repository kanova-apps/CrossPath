//
//  AvailabilityStatus+UI.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

extension AvailabilityStatus {

    var color: Color {
        switch self {
        case .available:
            .green

        case .busy:
            .orange

        case .networking:
            .blue

        case .socializing:
            .purple
        }
    }
}
