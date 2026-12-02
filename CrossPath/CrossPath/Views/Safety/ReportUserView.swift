//
//  ReportUserView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct ReportUserView: View {

    @EnvironmentObject
    private var viewModel: DiscoveryViewModel

    @Environment(\.dismiss)
    private var dismiss

    let profile: UserProfile

    @State private var reason: ReportReason = .harassment

    @State private var details = ""

    @State private var alsoBlock = true

    @State private var showPreparedAlert = false

    // MARK: - Body

    var body: some View {

        Form {

            profileSection

            reasonSection

            detailsSection

            blockingSection

            informationSection

            actionSection
        }
        .navigationTitle("Report User")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {

            ToolbarItem(placement: .cancellationAction) {

                Button("Cancel") {

                    dismiss()
                }
            }
        }
        .alert(
            "Report Prepared",
            isPresented: $showPreparedAlert
        ) {

            Button("Done") {

                dismiss()
            }

        } message: {

            Text(
                """
                Online reporting is not available yet. \
                Your report has not been submitted.
                """
            )
        }
    }

    // MARK: - Profile

    private var profileSection: some View {

        Section {

            LabeledContent(
                "Reporting",
                value: profile.name
            )
        }
    }

    // MARK: - Reason

    private var reasonSection: some View {

        Section("Report Reason") {

            ForEach(ReportReason.allCases) { item in

                Button {

                    reason = item

                } label: {

                    HStack(spacing: 12) {

                        Label(
                            item.title,
                            systemImage: item.icon
                        )
                        .foregroundStyle(.primary)

                        Spacer()

                        if reason == item {

                            Image(systemName: "checkmark")
                                .foregroundStyle(.teal)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(
                    reason == item ? .isSelected : []
                )
            }
        }
    }

    // MARK: - Details

    private var detailsSection: some View {

        Section {

            TextField(
                "Describe what happened",
                text: $details,
                axis: .vertical
            )
            .lineLimit(4...8)
            .onChange(of: details) { _, value in

                if value.count > 500 {

                    details = String(
                        value.prefix(500)
                    )
                }
            }

        } header: {

            Text("Additional Details")

        } footer: {

            Text("\(details.count)/500 characters")
        }
    }

    // MARK: - Blocking

    private var blockingSection: some View {

        Section {

            Toggle(
                "Also block this user",
                isOn: $alsoBlock
            )
            .tint(.teal)
        }
    }

    // MARK: - Information

    private var informationSection: some View {

        Section {

            Label(
                """
                Online reporting is not available yet. \
                No report will be sent to a moderation team.
                """,
                systemImage: "info.circle"
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Action

    private var actionSection: some View {

        Section {

            Button {

                prepareReport()

            } label: {

                Text(
                    alsoBlock
                        ? "Prepare Report and Block"
                        : "Prepare Report"
                )
                .font(.headline)
                .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: - Actions

    private func prepareReport() {

        if alsoBlock {

            guard viewModel.blockProfile(profile) else {
                return
            }
        }

        // Future integration:
        // ReportService.submit(
        //     profileID: profile.id,
        //     reason: reason,
        //     details: details
        // )

        showPreparedAlert = true
    }
}
