//
//  FavouriteButton.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct FavouriteButton: View {

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let isFavourite: Bool

    let action: () -> Void

    var body: some View {

        Button {

            action()

        } label: {

            Image(
                systemName: isFavourite
                    ? "heart.fill"
                    : "heart"
            )
            .font(.title3.weight(.medium))
            .foregroundStyle(
                isFavourite
                    ? Color.red
                    : Color.secondary
            )
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
            .scaleEffect(isFavourite && !reduceMotion ? 1.12 : 1.0)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: isFavourite)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            isFavourite
                ? "Remove from favourites"
                : "Add to favourites"
        )
        .accessibilityValue(
            isFavourite ? "Saved" : "Not saved"
        )
        .sensoryFeedback(
            .selection,
            trigger: isFavourite
        )
    }
}
