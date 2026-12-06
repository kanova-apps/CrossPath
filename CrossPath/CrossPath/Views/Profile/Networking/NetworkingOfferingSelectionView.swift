//
//  NetworkingOfferingSelectionView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct NetworkingOfferingSelectionView: View {

    @Environment(\.dismiss) private var dismiss

    @Binding var selectedOfferings: [NetworkingOffering]

    private var maximumSelection: Int {

        NetworkingSelectionPolicy.maximumOfferings
    }

    private var selectionCount: Int {

        selectedOfferings.count
    }

    // MARK: - Body

    var body: some View {

        List {

            headerSection

            ForEach(
                NetworkingGoalCategory.allCases
            ) { category in

                categorySection(category)
            }
        }
        .navigationTitle("Networking Offerings")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {

            ToolbarItem(placement: .topBarTrailing) {

                Button("Done") {

                    dismiss()
                }
                .fontWeight(.semibold)
                .tint(.teal)
            }
        }
        .onAppear {

            selectedOfferings =
                NetworkingSelectionPolicy.normalizeOfferings(
                    selectedOfferings
                )
        }
    }

    // MARK: - Header

    private var headerSection: some View {

        Section {

            VStack(
                alignment: .leading,
                spacing: 12
            ) {

                Label(
                    "What can you offer?",
                    systemImage: "hands.sparkles.fill"
                )
                .font(.title3.bold())
                .foregroundStyle(.teal)

                Text(
                    """
                    Select the skills, opportunities and support \
                    you can offer to other people.
                    """
                )
                .font(.subheadline)
                .foregroundStyle(.secondary)

                HStack {

                    Text(
                        "\(selectionCount) of \(maximumSelection) selected"
                    )
                    .font(.subheadline.weight(.medium))

                    Spacer()

                    Button("Clear All") {

                        selectedOfferings.removeAll()
                    }
                    .font(.subheadline)
                    .buttonStyle(.borderless)
                    .disabled(selectedOfferings.isEmpty)
                }

                ProgressView(
                    value: Double(selectionCount),
                    total: Double(maximumSelection)
                )
                .tint(.teal)
            }
            .padding(.vertical, 8)

        } footer: {

            Text(
                "Your offerings are shared with nearby users during discovery."
            )
        }
    }

    // MARK: - Category

    private func categorySection(
        _ category: NetworkingGoalCategory
    ) -> some View {

        Section {

            ForEach(
                NetworkingOffering.offerings(in: category)
            ) { offering in

                NetworkingSelectionRow(
                    title: offering.title,
                    icon: offering.icon,
                    isSelected:
                        selectedOfferings.contains(offering),
                    isEnabled:
                        canSelect(offering),
                    accent: .indigo
                ) {

                    toggleOffering(offering)
                }
            }

        } header: {

            Label(
                category.title,
                systemImage: category.icon
            )
        }
    }

    // MARK: - Selection

    private func canSelect(
        _ offering: NetworkingOffering
    ) -> Bool {

        selectedOfferings.contains(offering) ||

        NetworkingSelectionPolicy.canAddOffering(
            offering,
            to: selectedOfferings
        )
    }

    private func toggleOffering(
        _ offering: NetworkingOffering
    ) {

        if selectedOfferings.contains(offering) {

            selectedOfferings.removeAll {
                $0 == offering
            }

            return
        }

        guard NetworkingSelectionPolicy.canAddOffering(
            offering,
            to: selectedOfferings
        ) else {

            return
        }

        selectedOfferings.append(offering)
    }
}
