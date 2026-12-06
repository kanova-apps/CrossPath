//
//  NetworkingSelectionRow.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct NetworkingSelectionRow: View {

    let title: String

    let icon: String

    let isSelected: Bool

    let isEnabled: Bool

    var accent: Color = .teal

    let action: () -> Void

    var body: some View {

        Button(action: action) {

            HStack(spacing: 12) {

                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(accent)
                    .frame(width: 32, height: 32)
                    .background(
                        accent.opacity(0.1),
                        in: RoundedRectangle(cornerRadius: 8)
                    )

                Text(title)
                    .font(.body)
                    .foregroundStyle(.primary)

                Spacer()

                Image(
                    systemName: isSelected
                        ? "checkmark.circle.fill"
                        : "circle"
                )
                .font(.title3)
                .foregroundStyle(
                    isSelected
                        ? accent
                        : Color.secondary
                )
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.5)
        .accessibilityAddTraits(
            isSelected ? .isSelected : []
        )
    }
}
