//
//  IntelligentMatchingStatusView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct IntelligentMatchingStatusView: View {

    var body: some View {

        HStack(spacing: 12) {

            ProgressView()
                .tint(.teal)
                .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 4) {

                Text("Analyzing compatibility")
                    .font(.subheadline.weight(.semibold))

                Text(
                    "Finding meaningful connections and potential opportunities..."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(
                    horizontal: false,
                    vertical: true
                )
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .background(
            Color.teal.opacity(0.07),
            in: RoundedRectangle(cornerRadius: 14)
        )
        .accessibilityElement(children: .combine)
    }
}
