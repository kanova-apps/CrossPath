//
//  GoalAlignmentBadge.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct GoalAlignmentBadge: View {

    let alignment: GoalAlignmentType

    var body: some View {

        if alignment != .none {

            Label(
                alignment.title,
                systemImage: alignment.icon
            )
            .font(.caption2.weight(.semibold))
            .foregroundStyle(tintColor)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                tintColor.opacity(0.1),
                in: Capsule()
            )
            .accessibilityLabel(alignment.title)
        }
    }

    private var tintColor: Color {

        switch alignment {

        case .mutual:
            return .green

        case .outgoing:
            return .teal

        case .incoming:
            return .indigo

        case .none:
            return .secondary
        }
    }
}
