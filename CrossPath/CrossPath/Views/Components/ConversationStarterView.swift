//
//  ConversationStarterView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI
import UIKit

struct ConversationStarterView: View {

    let message: String

    @State private var isCopied = false

    // MARK: - Body

    var body: some View {

        VStack(alignment: .leading, spacing: 12) {

            headerView

            messageView

            copyButton
        }
        .padding(14)
        .background(
            Color.teal.opacity(0.07),
            in: RoundedRectangle(cornerRadius: 14)
        )
        .sensoryFeedback(
            .success,
            trigger: isCopied
        ) { _, newValue in

            newValue
        }
        .onChange(of: message) { _, _ in

            isCopied = false
        }
    }

    // MARK: - Header

    private var headerView: some View {

        Label(
            "Conversation Starter",
            systemImage: "bubble.left.and.bubble.right.fill"
        )
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.teal)
    }

    // MARK: - Message

    private var messageView: some View {

        Text(message)
            .font(.subheadline)
            .foregroundStyle(.primary)
            .fixedSize(
                horizontal: false,
                vertical: true
            )
            .textSelection(.enabled)
    }

    // MARK: - Copy

    private var copyButton: some View {

        Button {

            UIPasteboard.general.string = message

            isCopied = true

        } label: {

            Label(
                isCopied ? "Copied" : "Copy",
                systemImage: isCopied
                    ? "checkmark"
                    : "doc.on.doc"
            )
            .font(.caption.weight(.semibold))
            .foregroundStyle(.teal)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
        .buttonStyle(.bordered)
        .tint(.teal)
    }
}
