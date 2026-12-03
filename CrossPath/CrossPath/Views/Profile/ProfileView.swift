//
//  ProfileView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct ProfileView: View {

    @EnvironmentObject private var viewModel: DiscoveryViewModel

    @State private var interestInput = ""
    @State private var showSaved = false

    @FocusState private var focusedField: Field?
    
    @State private var showAvailability = false

    private enum Field: Hashable {
        case name
        case profession
        case bio
        case interest
    }

    // MARK: - Body

    var body: some View {
        Form {

            avatarSection

            Section("Networking Card") {
                NavigationLink("My Card & QR Scanner") { NetworkingCardView() }
            }

            Section("Preferences") {
                NavigationLink("Privacy & Security") { PrivacySettingsView() }
                NavigationLink("Notification Settings") { NotificationSettingsView(service: viewModel.smartNotifications) }
            }

            Section("Insights") {
                NavigationLink("Networking Insights") { NetworkingInsightsView(store: viewModel.networkingActivity) }
            }

            profileCompletionSection

            availabilitySection

            personalInformationSection

            interestsSection

            connectionIntentSection

            networkingPreferencesSection

            safetySection

            Section("Contact sharing") {
                NavigationLink("My contact details") { ContactSettingsView() }
            }
            privacySection

            bluetoothSharingSection

            saveSection
        }
        .navigationTitle("My Profile")
        .scrollDismissesKeyboard(.interactively)
        .sheet(isPresented: $showAvailability) {
            NavigationStack {
                AvailabilityView()
                    .environmentObject(viewModel)
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                if focusedField != .interest {
                    Spacer()

                    Button("Done") {
                        dismissKeyboard()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .alert(
            "Profile Saved",
            isPresented: $showSaved
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your profile has been updated.")
        }
        .onDisappear {
            dismissKeyboard()
        }
    }
    
    // MARK: - Profile Completion

    private var profileCompletionSection: some View {
        Section {
            ProfileCompletionView(
                result: viewModel.profileCompletion
            )
        }
    }
    
    // MARK: - Availability Section
    
    private var availabilitySection: some View {
        Section("Availability") {
            Button {
                showAvailability = true
            } label: {
                HStack {
                    Label(
                        "My Status",
                        systemImage: "person.crop.circle.badge.clock"
                    )
                    .foregroundStyle(.primary)

                    Spacer()

                    AvailabilityBadge(
                        availability:
                            viewModel.profile.currentAvailability
                    )

                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
        }
    }


    // MARK: - Avatar Section

    private var avatarSection: some View {
        Section {
            VStack(spacing: 12) {
                Text(
                    viewModel.profile.initials.isEmpty
                        ? "?"
                        : viewModel.profile.initials
                )
                .font(.largeTitle.bold())
                .foregroundStyle(.white)
                .frame(width: 100, height: 100)
                .background(
                    LinearGradient(
                        colors: [.teal, .blue],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .clipShape(Circle())

                Text(
                    viewModel.profile.name.isEmpty
                        ? "Your profile"
                        : viewModel.profile.name
                )
                .font(.title2.bold())
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical)
            .contentShape(Rectangle())
            .onTapGesture {
                dismissKeyboard()
            }
            .listRowBackground(Color.clear)
        }
    }

    // MARK: - Personal Information

    private var personalInformationSection: some View {
        Section("Personal Information") {
            TextField(
                "Display name",
                text: $viewModel.profile.name
            )
            .focused($focusedField, equals: .name)
            .submitLabel(.next)
            .onSubmit {
                focusedField = .profession
            }

            TextField(
                "Profession",
                text: $viewModel.profile.profession
            )
            .focused($focusedField, equals: .profession)
            .submitLabel(.next)
            .onSubmit {
                focusedField = .bio
            }

            TextField(
                "About me",
                text: $viewModel.profile.bio,
                axis: .vertical
            )
            .lineLimit(3...6)
            .focused($focusedField, equals: .bio)
        }
    }

    // MARK: - Interests Section

    private var interestsSection: some View {
        Section("Interests") {
            HStack {
                TextField("Add an interest", text: $interestInput)
                    .focused($focusedField, equals: .interest)
                    .submitLabel(.done)
                    .onSubmit {
                        addInterest()
                        dismissKeyboard()
                    }

                Button(action: addInterest) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.teal)
                }
                .buttonStyle(.borderless)
                .disabled(
                    interestInput
                        .trimmingCharacters(
                            in: .whitespacesAndNewlines
                        )
                        .isEmpty
                )
            }

            ForEach(
                viewModel.profile.interests,
                id: \.self
            ) { interest in
                HStack {
                    Text(interest)

                    Spacer()

                    Button(role: .destructive) {
                        dismissKeyboard()

                        viewModel.profile.interests.removeAll {
                            $0 == interest
                        }
                    } label: {
                        Image(systemName: "minus.circle")
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
    }

    // MARK: - Connection Intent

    private var connectionIntentSection: some View {
        Section("Looking For") {
            ForEach(ConnectionIntent.allCases) { intent in
                Button {
                    dismissKeyboard()
                    toggleIntent(intent)
                } label: {
                    HStack {
                        Label(
                            intent.title,
                            systemImage: intent.icon
                        )
                        .foregroundStyle(.primary)

                        Spacer()

                        if viewModel.profile.intents.contains(intent) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.teal)
                        } else {
                            Image(systemName: "circle")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Privacy

    private var privacySection: some View {

        Section {

            Label(
                "Discovery is disabled by default",
                systemImage: "shield.checkered"
            )

            Label(
                "No GPS location is collected",
                systemImage: "location.slash"
            )

            Label(
                "Your profile is shared only while discovery is active",
                systemImage: "person.crop.circle"
            )

            Label(
                "Encounter history is stored locally on your device",
                systemImage: "iphone"
            )

            Label(
                "Encounter history expires after 30 days",
                systemImage: "clock.arrow.circlepath"
            )

            Label(
                "You can delete your encounter history at any time",
                systemImage: "trash"
            )

            Label(
                "Nearby users may retain a copy of your shared profile",
                systemImage: "person.2"
            )

        } header: {

            Text("Privacy")

        } footer: {

            Text(
                """
                Use a nickname and avoid sharing phone numbers, \
                email addresses or sensitive personal information. \
                Stopping discovery prevents further profile sharing \
                but does not remove previously shared information.
                """
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Save Section

    private var saveSection: some View {

        Section {

            Button {

                saveProfile()

            } label: {

                Text("Save Profile")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .disabled(!canSaveProfile)
        }
    }
    
    private var canSaveProfile: Bool {

        BluetoothProfileCodec()
            .validate(viewModel.profile) == nil
    }

    // MARK: - Actions

    private func saveProfile() {

        dismissKeyboard()

        showSaved = viewModel.saveProfile()
    }
    

    private func addInterest() {
        defer {
            dismissKeyboard()
        }

        let interest = interestInput
            .trimmingCharacters(
                in: .whitespacesAndNewlines
            )

        guard !interest.isEmpty else {
            return
        }

        guard !viewModel.profile.interests.contains(
            where: {
                $0.caseInsensitiveCompare(interest)
                    == .orderedSame
            }
        ) else {
            interestInput = ""
            return
        }

        viewModel.profile.interests.append(interest)

        interestInput = ""
    }

    private func toggleIntent(
        _ intent: ConnectionIntent
    ) {
        if viewModel.profile.intents.contains(intent) {
            viewModel.profile.intents.removeAll {
                $0 == intent
            }
        } else {
            viewModel.profile.intents.append(intent)
        }
    }

    // MARK: - Keyboard Management

    private func dismissKeyboard() {
        focusedField = nil
    }
    
    
    // MARK: - Safety

    private var safetySection: some View {

        Section {

            NavigationLink {

                BlockedUsersView()

            } label: {

                HStack {

                    Label(
                        "Blocked Users",
                        systemImage: "hand.raised"
                    )

                    Spacer()

                    Text("\(viewModel.blockedProfileCount)")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }

        } header: {

            Text("Safety")

        } footer: {

            Text(
                """
                Manage profiles you have blocked. Blocking \
                applies locally to your device.
                """
            )
        }
    }
    
    
    // MARK: - Networking Preferences

    private var networkingPreferencesSection: some View {

        NetworkingPreferencesSection(
            goals: $viewModel.profile.networkingGoals,
            offerings: $viewModel.profile.networkingOfferings
        )
    }
    
    // MARK: - Bluetooth Sharing

    private var bluetoothSharingSection: some View {

        Section {

            ProfilePayloadSizeView(
                profile: viewModel.profile
            )

        } header: {

            Text("Bluetooth Sharing")

        } footer: {

            Text(
                "Your profile must fit within the Bluetooth sharing limit."
            )
        }
    }
}
