//
//  FavouriteButton.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct FavouriteButton: View {

    let isFavourite: Bool

    let action: () -> Void

    var body: some View {

        Button {

            var transaction = Transaction(animation: nil)

            transaction.disablesAnimations = true

            withTransaction(transaction) {

                action()
            }

        } label: {

            Image(
                systemName: isFavourite
                    ? "heart.fill"
                    : "heart"
            )
            .font(.system(size: 20, weight: .medium))
            .foregroundStyle(
                isFavourite
                    ? Color.red
                    : Color.secondary
            )
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            .contentTransition(.identity)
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
