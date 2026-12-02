//
//  OpportunityFilterView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct OpportunityFilterView: View {

    let types: [OpportunityType]

    @Binding var selectedType: OpportunityType?

    // MARK: - Body

    var body: some View {

        ScrollView(.horizontal, showsIndicators: false) {

            HStack(spacing: 8) {

                filterButton(
                    title: "All",
                    icon: "square.grid.2x2",
                    type: nil
                )

                ForEach(types) { type in

                    filterButton(
                        title: type.title,
                        icon: type.icon,
                        type: type
                    )
                }
            }
        }
    }

    // MARK: - Filter Button

    private func filterButton(
        title: String,
        icon: String,
        type: OpportunityType?
    ) -> some View {

        let isSelected = selectedType == type

        return Button {

            selectedType = type

        } label: {

            Label(title, systemImage: icon)
                .font(.caption.weight(.medium))
                .foregroundStyle(
                    isSelected ? Color.white : Color.primary
                )
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(
                    isSelected
                        ? Color.teal
                        : Color(uiColor: .secondarySystemBackground),
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(
            isSelected ? .isSelected : []
        )
    }
}
