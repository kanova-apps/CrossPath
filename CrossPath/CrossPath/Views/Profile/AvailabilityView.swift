//
//  AvailabilityView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct AvailabilityView: View {

    @Environment(\.dismiss)
    private var dismiss

    @EnvironmentObject
    private var viewModel: DiscoveryViewModel

    @FocusState
    private var isMessageFocused: Bool

    @State private var status: AvailabilityStatus = .busy

    @State private var duration: AvailabilityDuration = .oneHour

    @State private var message = ""

    private let maximumMessageLength = 60

    var body: some View {
        Form {
            statusSection

            messageSection

            durationSection

            informationSection
        }
        .navigationTitle("Availability")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("Save", action: save)
                    .fontWeight(.semibold)
            }

            ToolbarItemGroup(placement: .keyboard) {
                Spacer()

                Button("Done") {
                    isMessageFocused = false
                }
            }
        }
        .onAppear(perform: loadAvailability)
    }

    // MARK: - Status

    private var statusSection: some View {
        Section("Current Status") {
            ForEach(AvailabilityStatus.allCases) { item in
                Button {
                    isMessageFocused = false
                    status = item
                } label: {
                    statusRow(item)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func statusRow(
        _ item: AvailabilityStatus
    ) -> some View {
        HStack(spacing: 12) {
            Image(systemName: item.icon)
                .font(.title3)
                .foregroundStyle(item.color)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)

                Text(item.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Image(
                systemName: status == item
                    ? "checkmark.circle.fill"
                    : "circle"
            )
            .foregroundStyle(
                status == item
                    ? item.color
                    : Color.secondary
            )
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }

    // MARK: - Message

    private var messageSection: some View {
        Section("Status Message") {
            TextField(
                "What are you looking for?",
                text: $message,
                axis: .vertical
            )
            .lineLimit(2...4)
            .focused($isMessageFocused)
            .onChange(of: message) { _, newValue in
                message = String(
                    newValue.prefix(maximumMessageLength)
                )
            }

            Text(
                "\(message.count)/\(maximumMessageLength)"
            )
            .font(.caption2)
            .foregroundStyle(.secondary)
            .frame(
                maxWidth: .infinity,
                alignment: .trailing
            )
        }
    }

    // MARK: - Duration

    private var durationSection: some View {
        Section("Available For") {
            Picker("Duration", selection: $duration) {
                ForEach(AvailabilityDuration.allCases) { item in
                    Text(item.title)
                        .tag(item)
                }
            }
            .pickerStyle(.inline)
        }
    }

    // MARK: - Information

    private var informationSection: some View {
        Section {
            Label(
                "Your status is shared only while discovery is active.",
                systemImage: "shield.checkered"
            )

            Label(
                "Your status becomes Busy when the selected duration expires.",
                systemImage: "clock"
            )
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    // MARK: - Actions

    private func loadAvailability() {
        let availability =
            viewModel.profile.currentAvailability

        status = availability.effectiveStatus
        message = availability.effectiveMessage

        if let expiresAt = availability.expiresAt,
           !availability.isExpired {

            let remainingMinutes =
                expiresAt.timeIntervalSinceNow / 60

            duration = AvailabilityDuration.allCases
                .filter { $0 != .indefinite }
                .min {
                    abs(Double($0.rawValue) - remainingMinutes)
                    <
                    abs(Double($1.rawValue) - remainingMinutes)
                } ?? .oneHour

        } else {
            duration = .oneHour
        }
    }

    private func save() {
        isMessageFocused = false

        let availability = UserAvailability(
            status: status,
            message: message.trimmingCharacters(
                in: .whitespacesAndNewlines
            ),
            expiresAt: duration.expirationDate
        )

        if viewModel.updateAvailability(availability) {

            dismiss()
        }
    }
}

