//
//  NetworkingGoalSelectionView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct NetworkingGoalSelectionView: View {

    @Environment(\.dismiss) private var dismiss

    @Binding var selectedGoals: [NetworkingGoal]

    private var maximumSelection: Int {

        NetworkingSelectionPolicy.maximumGoals
    }

    private var selectionCount: Int {

        selectedGoals.count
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
        .navigationTitle("Networking Goals")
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

            selectedGoals =
                NetworkingSelectionPolicy.normalizeGoals(
                    selectedGoals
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
                    "What are you looking for?",
                    systemImage: "target"
                )
                .font(.title3.bold())
                .foregroundStyle(.teal)

                Text(
                    """
                    Choose your networking goals to discover \
                    people who can help you achieve them.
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

                        selectedGoals.removeAll()
                    }
                    .font(.subheadline)
                    .buttonStyle(.borderless)
                    .disabled(selectedGoals.isEmpty)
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
                "Your selected goals are shared with nearby users during discovery."
            )
        }
    }

    // MARK: - Category

    private func categorySection(
        _ category: NetworkingGoalCategory
    ) -> some View {

        Section {

            ForEach(
                NetworkingGoal.goals(in: category)
            ) { goal in

                NetworkingSelectionRow(
                    title: goal.title,
                    icon: goal.icon,
                    isSelected: selectedGoals.contains(goal),
                    isEnabled: canSelect(goal)
                ) {

                    toggleGoal(goal)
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
        _ goal: NetworkingGoal
    ) -> Bool {

        selectedGoals.contains(goal) ||

        NetworkingSelectionPolicy.canAddGoal(
            goal,
            to: selectedGoals
        )
    }

    private func toggleGoal(
        _ goal: NetworkingGoal
    ) {

        if selectedGoals.contains(goal) {

            selectedGoals.removeAll {
                $0 == goal
            }

            return
        }

        guard NetworkingSelectionPolicy.canAddGoal(
            goal,
            to: selectedGoals
        ) else {

            return
        }

        selectedGoals.append(goal)
    }
}
