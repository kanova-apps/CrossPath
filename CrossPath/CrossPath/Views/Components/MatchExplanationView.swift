//
//  MatchExplanationView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct MatchExplanationView: View {

    let result: MatchExplanationResult

    // MARK: - Body

    var body: some View {

        VStack(alignment: .leading, spacing: 16) {

            explanationsView

            if let conversationStarter =
                result.conversationStarter,

               !conversationStarter.isEmpty {

                Divider()

                ConversationStarterView(
                    message: conversationStarter
                )
            }

            disclaimerView
        }
        .padding(.vertical, 8)
    }

    // MARK: - Explanations

    private var explanationsView: some View {

        VStack(alignment: .leading, spacing: 16) {

            ForEach(result.explanations) { explanation in

                MatchExplanationRow(
                    explanation: explanation
                )
            }
        }
    }

    // MARK: - Disclaimer

    private var disclaimerView: some View {

        Label(
            """
            Suggestions are based on shared profile \
            information and estimated compatibility.
            """,
            systemImage: "info.circle"
        )
        .font(.caption2)
        .foregroundStyle(.secondary)
    }
}
