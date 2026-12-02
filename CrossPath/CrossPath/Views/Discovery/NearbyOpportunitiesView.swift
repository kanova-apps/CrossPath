//
//  NearbyOpportunitiesView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct NearbyOpportunitiesView: View {

    let opportunities: [ConnectionOpportunity]

    let onSelect: (ConnectionOpportunity) -> Void

    @State private var selectedType: OpportunityType?

    private let opportunityService =
        OpportunityDiscoveryService()

    // MARK: - Computed Properties

    private var availableTypes: [OpportunityType] {

        opportunityService.availableTypes(
            in: opportunities
        )
    }

    private var filteredOpportunities: [ConnectionOpportunity] {

        opportunityService.filter(
            opportunities,
            by: selectedType
        )
    }

    // MARK: - Body

    var body: some View {

        VStack(alignment: .leading, spacing: 14) {

            headerView

            Text(
                "Discover potential collaborations with people around you."
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)

            if availableTypes.count > 1 {

                OpportunityFilterView(
                    types: availableTypes,
                    selectedType: $selectedType
                )
            }

            if filteredOpportunities.isEmpty {

                emptyView

            } else {

                opportunitiesList
            }

            disclaimerView
        }
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
        .onChange(of: availableTypes) { _, newTypes in

            guard let selectedType else {
                return
            }

            if !newTypes.contains(selectedType) {

                self.selectedType = nil
            }
        }
    }

    // MARK: - Header

    private var headerView: some View {

        HStack(spacing: 8) {

            Image(systemName: "sparkles")
                .font(.title3)
                .foregroundStyle(.teal)

            Text("Nearby Opportunities")
                .font(.headline)

            Spacer(minLength: 4)

            Text("\(filteredOpportunities.count) found")
                .font(.caption.weight(.medium))
                .foregroundStyle(.teal)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Color.teal.opacity(0.10),
                    in: Capsule()
                )
        }
    }

    // MARK: - Opportunities

    private var opportunitiesList: some View {

        LazyVStack(spacing: 12) {

            ForEach(filteredOpportunities) { opportunity in

                Button {

                    onSelect(opportunity)

                } label: {

                    OpportunityCardView(
                        opportunity: opportunity
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Empty State

    private var emptyView: some View {

        VStack(spacing: 12) {

            Image(systemName: "sparkle.magnifyingglass")
                .font(.largeTitle)
                .foregroundStyle(.secondary)

            Text("No Opportunities Found")
                .font(.subheadline.weight(.semibold))

            Text("Try selecting another opportunity category.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button("Show All Opportunities") {

                selectedType = nil
            }
            .font(.subheadline.weight(.medium))
            .tint(.teal)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
    }

    // MARK: - Disclaimer

    private var disclaimerView: some View {

        Label(
            """
            Opportunities are estimated from shared \
            profiles and are not confirmed offers.
            """,
            systemImage: "info.circle"
        )
        .font(.caption2)
        .foregroundStyle(.secondary)
    }
}
