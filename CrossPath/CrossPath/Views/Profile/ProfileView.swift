//
//  ProfileView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct ProfileView: View {

    @EnvironmentObject private var viewModel: DiscoveryViewModel

    @EnvironmentObject private var authentication: AuthenticationViewModel

    @State private var interestInput = ""
    @State private var showSaved = false

    @FocusState private var focusedField: Field?
    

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
            Section {
                NavigationLink {
                    editProfileScreen
                } label: {
                    Label("Edit Profile", systemImage: "person.crop.circle")
                }
                NavigationLink {
                    AvailabilityView()
                } label: {
                    HStack {
                        Label("My Status", systemImage: "clock")
                        Spacer()
                        AvailabilityBadge(availability: viewModel.profile.currentAvailability)
                    }
                }
            }
            Section("Settings") {
                NavigationLink { networkingScreen } label: {
                    Label("Networking", systemImage: "person.2")
                }
                #if DEBUG || CROSSPATH_BETA || CROSSPATH_PRODUCTION_NETWORKING
                NavigationLink { accountScreen } label: {
                    Label("Account", systemImage: "person.crop.circle.badge.checkmark")
                }
                #endif
                NavigationLink { privacyScreen } label: {
                    Label("Privacy & Safety", systemImage: "lock.shield")
                }
                NavigationLink {
                    NotificationSettingsView(service: viewModel.smartNotifications)
                } label: {
                    Label("Notifications", systemImage: "bell")
                }
                NavigationLink {
                    Form { LegalSupportSection() }
                        .navigationTitle("Help & Legal")
                } label: {
                    Label("Help & Legal", systemImage: "questionmark.circle")
                }
            }
        }
        .navigationTitle("My Profile")
        .tint(CrossPathTheme.accent)
    }

    private var editProfileScreen: some View {
        Form {
            profileCompletionSection
            personalInformationSection
            availabilitySection
            interestsSection
            connectionIntentSection
            networkingPreferencesSection
            bluetoothSharingSection
            saveSection
            #if DEBUG || CROSSPATH_BETA || CROSSPATH_PRODUCTION_NETWORKING
            if authentication.signedIn && !authentication.profileSyncMessage.isEmpty {
                Section("Cloud profile") { Text(authentication.profileSyncMessage).font(.caption) }
            }
            #endif
        }
        .navigationTitle("Edit Profile")
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { dismissKeyboard() }
            }
        }
        .alert("Profile Saved", isPresented: $showSaved) {
            Button("OK", role: .cancel) {}
        } message: { Text("Your profile has been updated.") }
        .onDisappear { dismissKeyboard() }
    }

    private var networkingScreen: some View {
        Form {
            Section("Networking tools") {
                NavigationLink { NetworkingCardView() } label: {
                    Label("My Card & QR Scanner", systemImage: "qrcode")
                }
                NavigationLink { ContactSettingsView() } label: {
                    Label("My contact details", systemImage: "person.crop.rectangle")
                }
                NavigationLink { NetworkingInsightsView(store: viewModel.networkingActivity) } label: {
                    Label("Networking Insights", systemImage: "chart.bar")
                }
                #if DEBUG || CROSSPATH_BETA
                NavigationLink { AdvancedProximityView() } label: {
                    Label("Advanced Proximity", systemImage: "wave.3.right")
                }
                #endif
            }
        }
        .navigationTitle("Networking")
    }

    #if DEBUG || CROSSPATH_BETA || CROSSPATH_PRODUCTION_NETWORKING
    private var accountScreen: some View {
        Form {
            NavigationLink { CloudAccountView() } label: {
                Label("Cloud Account", systemImage: "person.crop.circle")
            }
            if authentication.configured && authentication.signedIn && !authentication.recovery {
                NavigationLink { CloudProfileToolsView() } label: {
                    Label("Cloud Profile Tools", systemImage: "icloud")
                }
                NavigationLink { CloudConnectionsView() } label: {
                    Label("Connections & Messages", systemImage: "person.2")
                }
            }
        }
        .navigationTitle("Account")
    }
    #endif

    private var privacyScreen: some View {
        Form {
            NavigationLink { PrivacySettingsView() } label: {
                Label("Privacy & Security", systemImage: "lock.shield")
            }
            NavigationLink { PersonalDataManagementView() } label: {
                Label("Personal Data", systemImage: "externaldrive")
            }
            safetySection
            privacySection
        }
        .navigationTitle("Privacy & Safety")
    }

    // MARK: - Profile Completion

    private var profileCompletionSection: some View {
        Section {
            ProfileCompletionView(
                result: viewModel.profileCompletion
            )
        }
    }
    
    // MARK: - Avatar Section

    private var avatarSection: some View {
        Section {
            VStack(spacing: CrossPathTheme.Spacing.md) {
                Text(viewModel.profile.initials.isEmpty ? "?" : viewModel.profile.initials)
                    .font(.largeTitle.bold())
                    .foregroundStyle(CrossPathTheme.radarBackground)
                    .padding(CrossPathTheme.Spacing.lg)
                    .frame(minWidth: 80, minHeight: 80)
                    .background(Color(red: 0.25, green: 0.90, blue: 0.83), in: Circle())
                    .accessibilityHidden(true)
                Text(viewModel.profile.name.isEmpty ? "Your profile" : viewModel.profile.name)
                    .font(.title2.bold())
                    .foregroundStyle(.white)
                if !viewModel.profile.profession.isEmpty {
                    Text(viewModel.profile.profession)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.8))
                }
                Text("Make meaningful connections")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.8))
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(CrossPathTheme.Spacing.xl)
            .background(CrossPathTheme.radarBackground, in: RoundedRectangle(cornerRadius: CrossPathTheme.Radius.large))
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
    
    // MARK: - Availability

    private var availabilitySection: some View {
        Section {
            NavigationLink {
                AvailabilityView()
            } label: {
                HStack {
                    Label("My Status", systemImage: "clock")

                    Spacer()

                    AvailabilityBadge(
                        availability: viewModel.profile.currentAvailability
                    )
                }
            }
        } header: {
            Text("Availability")
        } footer: {
            Text("Let nearby people know when you're available to connect.")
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
                        .foregroundStyle(CrossPathTheme.accent)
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
                                .foregroundStyle(CrossPathTheme.accent)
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

            #if DEBUG || CROSSPATH_BETA || CROSSPATH_PRODUCTION_NETWORKING
            Label("Optional location discovery shares rounded coordinates during discovery", systemImage: "location")
            #else
            Label("No GPS location is collected for discovery", systemImage: "location.slash")
            #endif

            Label(
                "Local discovery shares your profile while active",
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
            .buttonStyle(CrossPathPrimaryButtonStyle())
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
        #if DEBUG || CROSSPATH_BETA || CROSSPATH_PRODUCTION_NETWORKING
        if showSaved && authentication.profileSyncEnabled {
            let savedProfile = viewModel.profile
            Task { await authentication.syncProfile(savedProfile) }
        }
        #endif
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

            NavigationLink {
                Form {
                    Section("Protect yourself") {
                        NavigationLink("Blocked Users") { BlockedUsersView() }
                        Text("Report a profile from its safety menu or chat. Blocking works locally even without internet. Do not share passwords, verification codes or sensitive contact information.")
                    }
                    Section("Reporting") {
                        Text("Online reporting is available for supported discovery sources. A receipt confirms submission, not a moderation decision. Email reporting is available as a fallback.")
                        Text("For immediate danger, contact local emergency services.")
                    }
                    LegalSupportSection()
                    Section("Your data") {
                        NavigationLink("Personal data") { PersonalDataManagementView() }
                    }
                }
                .navigationTitle("Safety Center")
            } label: {
                Label("Safety Center", systemImage: "shield.checkered")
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
