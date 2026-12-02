//
//  AvailabilityBadge.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct AvailabilityBadge: View {

    let availability: UserAvailability

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            badge
        }
    }

    private var badge: some View {
        let status = availability.effectiveStatus

        return HStack(spacing: 5) {
            Circle()
                .fill(status.color)
                .frame(width: 7, height: 7)

            Text(status.title)
                .font(.caption2.weight(.semibold))
        }
        .foregroundStyle(status.color)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(
            status.color.opacity(0.1),
            in: Capsule()
        )
    }
}

