//
//  ProfilePayloadSizeView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-02.
//

import SwiftUI

struct ProfilePayloadSizeView: View {

    let profile: UserProfile

    private let codec = BluetoothProfileCodec()

    private var maximumSize: Int {

        BluetoothProfileCodec.maximumPayloadSize
    }

    var body: some View {

        if let usedSize = try? codec.payloadSize(
            for: profile
        ) {

            sizeContent(usedSize: usedSize)

        } else {

            Label(
                "Unable to calculate profile size.",
                systemImage: "exclamationmark.circle"
            )
            .font(.caption)
            .foregroundStyle(.red)
        }
    }

    private func sizeContent(
        usedSize: Int
    ) -> some View {

        let progress =
            Double(usedSize) / Double(maximumSize)

        let color = sizeColor(progress)

        return VStack(
            alignment: .leading,
            spacing: 10
        ) {

            HStack {

                Label(
                    "Bluetooth Profile Size",
                    systemImage: "antenna.radiowaves.left.and.right"
                )
                .font(.subheadline.weight(.medium))

                Spacer()

                Text("\(usedSize)/\(maximumSize) B")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(color)
                    .monospacedDigit()
            }

            ProgressView(
                value: min(max(progress, 0), 1)
            )
            .tint(color)

            Text(sizeMessage(usedSize))
                .font(.caption)
                .foregroundStyle(color)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private func sizeColor(
        _ progress: Double
    ) -> Color {

        if progress > 1 {

            return .red
        }

        if progress >= 0.8 {

            return .orange
        }

        return .teal
    }

    private func sizeMessage(
        _ usedSize: Int
    ) -> String {

        if usedSize > maximumSize {

            return """
                Profile exceeds the Bluetooth limit \
                by \(usedSize - maximumSize) bytes. \
                Shorten your biography or interests.
                """
        }

        return """
            \(maximumSize - usedSize) bytes remaining \
            for Bluetooth sharing.
            """
    }
}
