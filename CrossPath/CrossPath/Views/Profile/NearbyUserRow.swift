//
//  NearbyUserRow.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct NearbyUserRow: View {

    let user: NearbyUser

    var body: some View {

        HStack(spacing: 14) {

            avatar

            VStack(alignment: .leading, spacing: 5) {

                Text(user.profile.name)
                    .font(.headline)

                if !user.profile.profession.isEmpty {

                    Text(user.profile.profession)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Label(
                    user.proximity.title,
                    systemImage: "location.circle"
                )
                .font(.caption)
                .foregroundStyle(.teal)
            }

            Spacer()

            VStack(spacing: 4) {

                Text("\(user.matchScore)%")
                    .font(.headline)
                    .foregroundStyle(.teal)

                Text("Match")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(
            Color.secondary.opacity(0.07)
        )
        .clipShape(
            RoundedRectangle(cornerRadius: 16)
        )
    }

    private var avatar: some View {

        Text(user.profile.initials)
            .font(.title3.bold())
            .foregroundStyle(.white)
            .frame(width: 56, height: 56)
            .background(
                LinearGradient(
                    colors: [.teal, .blue],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(Circle())
    }
}
