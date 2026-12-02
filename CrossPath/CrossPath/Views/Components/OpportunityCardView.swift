//
//  OpportunityCardView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct OpportunityCardView: View {

    let opportunity: ConnectionOpportunity

    // MARK: - Body

    var body: some View {

        VStack(alignment: .leading, spacing: 14) {

            headerView

            Text(opportunity.explanation)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(
                    horizontal: false,
                    vertical: true
                )

            Divider()

            profileView
        }
        .padding(16)
        .background(
            Color(uiColor: .secondarySystemBackground),
            in: RoundedRectangle(cornerRadius: 16)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(
                    tintColor.opacity(0.15),
                    lineWidth: 1
                )
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    // MARK: - Header

    private var headerView: some View {

        HStack(alignment: .top, spacing: 12) {

            iconView

            VStack(alignment: .leading, spacing: 4) {

                Text(opportunity.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)

                Text("Potential opportunity")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 4)

            scoreView
        }
    }

    // MARK: - Icon

    private var iconView: some View {

        Image(systemName: opportunity.icon)
            .font(.system(size: 20, weight: .medium))
            .foregroundStyle(tintColor)
            .frame(width: 46, height: 46)
            .background(
                tintColor.opacity(0.12),
                in: RoundedRectangle(cornerRadius: 12)
            )
            .accessibilityHidden(true)
    }

    // MARK: - Score

    private var scoreView: some View {

        VStack(alignment: .trailing, spacing: 4) {

            Text("\(opportunity.opportunityScore)%")
                .font(.title3.bold())
                .foregroundStyle(tintColor)
                .contentTransition(.numericText())

            Text("Opportunity")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Profile

    private var profileView: some View {

        HStack(spacing: 10) {

            avatarView

            VStack(alignment: .leading, spacing: 4) {

                Text(opportunity.profile.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)

                if !opportunity.profile.profession.isEmpty {

                    Text(opportunity.profile.profession)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 4)

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
    }

    // MARK: - Avatar

    private var avatarView: some View {

        Text(
            opportunity.profile.initials.isEmpty
                ? "?"
                : opportunity.profile.initials
        )
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(tintColor)
        .frame(width: 40, height: 40)
        .background(
            tintColor.opacity(0.12),
            in: Circle()
        )
        .accessibilityHidden(true)
    }

    // MARK: - Color

    private var tintColor: Color {

        switch opportunity.type {

        case .startupCollaboration:
            return .purple

        case .investment:
            return .green

        case .productDevelopment:
            return .blue

        case .technologyCollaboration:
            return .indigo

        case .researchCollaboration:
            return .teal

        case .mentorship:
            return .orange

        case .education:
            return .cyan

        case .creativeCollaboration:
            return .pink

        case .marketingCollaboration:
            return .mint

        case .professionalNetworking:
            return .teal
            
        case .careerOpportunity:
            return .blue

        case .talentRecruitment:
            return .indigo

        case .businessPartnership:
            return .teal

        case .communityConnection:
            return .mint

        case .friendship:
            return .pink

        case .travelCompanionship:
            return .cyan

        case .sportsActivity:
            return .orange
        }
    }
}
