//
//  DiscoveryDurationPicker.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct DiscoveryDurationPicker: View {

    @Binding var selection: DiscoveryDuration

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {

            Text("Discovery Duration")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                ForEach(DiscoveryDuration.allCases) { duration in
                    durationButton(duration)
                }
            }
        }
    }

    private func durationButton(
        _ duration: DiscoveryDuration
    ) -> some View {

        let isSelected = selection == duration

        return Button {
            selection = duration
        } label: {

            Text(duration.shortTitle)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(
                    isSelected
                        ? Color.teal
                        : Color.secondary
                )
                .frame(maxWidth: .infinity)
                .frame(minHeight: 42)
                .background(
                    isSelected
                        ? Color.teal.opacity(0.12)
                        : Color(uiColor: .tertiarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 10)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(
                            isSelected
                                ? Color.teal
                                : Color.clear,
                            lineWidth: 1
                        )
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(duration.title)
        .accessibilityAddTraits(
            isSelected ? .isSelected : []
        )
    }
}
