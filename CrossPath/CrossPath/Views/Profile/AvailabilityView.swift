import SwiftUI

struct AvailabilityView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var viewModel: DiscoveryViewModel
    @FocusState private var isMessageFocused: Bool
    @State private var status: AvailabilityStatus = .available
    @State private var duration: AvailabilityDuration = .indefinite
    @State private var message = ""
    @State private var original: UserAvailability?
    @State private var originalDuration: AvailabilityDuration = .indefinite
    @State private var showDiscard = false
    private let maximumMessageLength = 60

    private var trimmedMessage: String {
        message.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var hasChanges: Bool {
        guard let original else { return false }
        return status != original.status || trimmedMessage != original.message || duration != originalDuration
    }

    var body: some View {
        Form {
            Section {
                ForEach(AvailabilityStatus.allCases) { item in
                    Button {
                        isMessageFocused = false
                        status = item
                    } label: {
                        statusRow(item)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(status == item ? .isSelected : [])
                }
            } header: {
                Text("Your status")
            } footer: {
                Text("Let nearby people know how you prefer to connect.")
            }

            Section {
                VStack(alignment: .trailing, spacing: 8) {
                    TextField("e.g. Open to meeting new people", text: $message, axis: .vertical)
                        .lineLimit(2...3)
                        .focused($isMessageFocused)
                        .onChange(of: message) { _, value in
                            if value.count > maximumMessageLength {
                                message = String(value.prefix(maximumMessageLength))
                            }
                        }
                    Text("\(message.count)/\(maximumMessageLength)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("\(message.count) of \(maximumMessageLength) characters")
                }
                .padding(.vertical, 4)
            } header: {
                Text("Status message (optional)")
            }

            Section {
                Picker(selection: $duration) {
                    ForEach(AvailabilityDuration.allCases) { item in
                        Text(item == .indefinite ? "Until changed" : item.title).tag(item)
                    }
                } label: {
                    Label("Duration", systemImage: "clock")
                }
                .pickerStyle(.menu)
            } header: {
                Text("Status duration")
            } footer: {
                if duration != .indefinite {
                    Text("Your status becomes Busy when the selected duration expires.")
                }
            }

            Section {
                Label("Your status is shared only while discovery is active.", systemImage: "lock.shield")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .listRowBackground(Color.clear)
            }
        }
        .navigationTitle("Availability")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .tabBar)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    if hasChanges { showDiscard = true } else { dismiss() }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", action: save)
                    .fontWeight(.semibold)
                    .disabled(!hasChanges)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { isMessageFocused = false }
            }
        }
        .confirmationDialog("Discard unsaved changes?", isPresented: $showDiscard, titleVisibility: .visible) {
            Button("Discard changes", role: .destructive) { dismiss() }
            Button("Keep editing", role: .cancel) {}
        }
        .interactiveDismissDisabled(hasChanges)
        .onAppear { if original == nil { loadAvailability() } }
    }

    private func statusRow(_ item: AvailabilityStatus) -> some View {
        HStack(spacing: 12) {
            Image(systemName: item.icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(item.color)
                .frame(width: 38, height: 38)
                .background(item.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 11))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title).font(.body.weight(.semibold)).foregroundStyle(.primary)
                Text(item.subtitle).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Image(systemName: status == item ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(status == item ? item.color : Color.secondary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
    }

    private func loadAvailability() {
        let availability = viewModel.profile.currentAvailability
        status = availability.effectiveStatus
        message = availability.effectiveMessage
        if let expiresAt = availability.expiresAt, !availability.isExpired {
            let remaining = expiresAt.timeIntervalSinceNow / 60
            duration = AvailabilityDuration.allCases.filter { $0 != .indefinite }.min {
                abs(Double($0.rawValue) - remaining) < abs(Double($1.rawValue) - remaining)
            } ?? .oneHour
        } else {
            duration = .indefinite
        }
        originalDuration = duration
        original = UserAvailability(status: status, message: trimmedMessage,
                                    expiresAt: availability.isExpired ? nil : availability.expiresAt)
    }

    private func save() {
        guard hasChanges else { return }
        isMessageFocused = false
        // Preserve an existing deadline when editing only the message or status.
        let expiration = duration == originalDuration ? original?.expiresAt : duration.expirationDate
        let availability = UserAvailability(status: status, message: trimmedMessage, expiresAt: expiration)
        if viewModel.updateAvailability(availability) { dismiss() }
    }
}
