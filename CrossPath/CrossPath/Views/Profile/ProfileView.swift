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
    @State private var lastSavedProfile: UserProfile?
    @State private var saveTask: Task<Void, Never>?
    @State private var saveStatus = ""
    @State private var savedStatusTask: Task<Void, Never>?
    @State private var cloudTask: Task<Void, Never>?
    @State private var pendingCloudProfile: UserProfile?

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
            #if DEBUG || CROSSPATH_BETA || CROSSPATH_PRODUCTION_NETWORKING
            if authentication.signedIn && !authentication.profileSyncMessage.isEmpty {
                Section("Cloud profile") { Text(authentication.profileSyncMessage).font(.caption) }
            }
            #endif
        }
        .navigationTitle("Edit Profile")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .scrollDismissesKeyboard(.immediately)
        .toolbar {
            if #available(iOS 26.0, *) {
                ToolbarItem(placement: .topBarTrailing) {
                    saveStatusIndicator
                }
                .sharedBackgroundVisibility(.hidden)
            } else {
                ToolbarItem(placement: .topBarTrailing) {
                    saveStatusIndicator
                }
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { dismissKeyboard() }
            }
        }
        .onAppear {
            if lastSavedProfile == nil { lastSavedProfile = viewModel.profile }
            savedStatusTask?.cancel()
            if saveStatus == "Saved" { saveStatus = "" }
        }
        .onChange(of: viewModel.profile) { _, _ in scheduleSave() }
        .onDisappear {
            dismissKeyboard()
            saveTask?.cancel()
            persistChanges()
            savedStatusTask?.cancel()
            if saveStatus == "Saved" { saveStatus = "" }
        }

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
            .padding(16)
            .background(CrossPathTheme.radarBackground, in: RoundedRectangle(cornerRadius: CrossPathTheme.Radius.large))
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
    }
    
    // MARK: - Avatar Section

    private var avatarSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 14) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 14) { profileAvatar; profileIdentity }
                    VStack(alignment: .leading, spacing: 10) { profileAvatar; profileIdentity }
                }
                Divider().overlay(.white.opacity(0.18))
                HStack {
                    Text("Profile strength").foregroundStyle(.white.opacity(0.8))
                    Spacer()
                    Text("\(viewModel.profileCompletion.score)% complete")
                        .fontWeight(.semibold)
                        .foregroundStyle(profileTeal)
                }
                .font(.subheadline)
                ProgressView(value: min(1, max(0, viewModel.profileCompletion.progress)))
                    .tint(profileTeal)
                    .accessibilityLabel("Profile strength")
                    .accessibilityValue("\(viewModel.profileCompletion.score) percent")
                NavigationLink {
                    editProfileScreen
                } label: {
                    Label("Edit Profile", systemImage: "pencil")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundStyle(CrossPathTheme.radarBackground)
                        .background(profileTeal, in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
            }
            .padding(16)
            .background(CrossPathTheme.radarBackground, in: RoundedRectangle(cornerRadius: CrossPathTheme.Radius.large))
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
    }

    private var profileTeal: Color { Color(red: 0.47, green: 0.87, blue: 0.83) }

    private var profileAvatar: some View {
        Text(viewModel.profile.initials.isEmpty ? "?" : viewModel.profile.initials)
            .font(.title2.bold())
            .foregroundStyle(CrossPathTheme.radarBackground)
            .frame(minWidth: 64, minHeight: 64)
            .background(profileTeal, in: Circle())
            .accessibilityHidden(true)
    }

    private var profileIdentity: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(viewModel.profile.name.isEmpty ? "Your profile" : viewModel.profile.name)
                .font(.title2.bold())
                .foregroundStyle(.white)
            if !viewModel.profile.profession.isEmpty {
                Text(viewModel.profile.profession)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.8))
            }
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                let status = viewModel.profile.currentAvailability.effectiveStatus
                Label(status.title, systemImage: "circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Personal Information

    private var personalInformationSection: some View {
        Section("Personal Information") {
            VStack(alignment: .leading, spacing: 5) {
                Text("Display name").font(.caption).foregroundStyle(.secondary)
                TextField(
                    "Display name",
                    text: $viewModel.profile.name
                )
                .textInputAutocapitalization(.words)
                .focused($focusedField, equals: .name)
                .submitLabel(.next)
                .onSubmit {
                    focusedField = .profession
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Profession").font(.caption).foregroundStyle(.secondary)
                TextField(
                    "Profession",
                    text: $viewModel.profile.profession
                )
                .textInputAutocapitalization(.words)
                .focused($focusedField, equals: .profession)
                .submitLabel(.next)
                .onSubmit {
                    focusedField = .bio
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("About me").font(.caption).foregroundStyle(.secondary)
                TextField(
                    "About me",
                    text: $viewModel.profile.bio,
                    axis: .vertical
                )
                .textInputAutocapitalization(.sentences)
                .lineLimit(3...6)
                .focused($focusedField, equals: .bio)
            }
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
                    .textInputAutocapitalization(.words)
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

    private var saveStatusIndicator: some View {
        HStack(spacing: 4) {
            if saveStatus == "Saved" {
                Image(systemName: "checkmark.circle.fill")
                    .accessibilityHidden(true)
            }
            Text(saveStatus)
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(saveStatus == "Saved" ? CrossPathTheme.accent : Color.secondary)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
        .frame(minWidth: 96, alignment: .trailing)
        .opacity(saveStatus.isEmpty ? 0 : 1)
        .accessibilityHidden(saveStatus.isEmpty)
        .accessibilityLabel(saveStatus)
    }

    private func scheduleSave() {
        saveTask?.cancel()
        guard viewModel.profile != lastSavedProfile else {
            if saveStatus != "Saved" { saveStatus = "" }
            return
        }
        savedStatusTask?.cancel()
        saveStatus = "Unsaved"
        saveTask = Task { @MainActor in
            do { try await Task.sleep(for: .milliseconds(800)) } catch { return }
            guard !Task.isCancelled else { return }
            saveStatus = "Saving…"
            persistChanges()
        }
    }

    private func persistChanges() {
        guard lastSavedProfile != nil, viewModel.profile != lastSavedProfile else { return }
        guard BluetoothProfileCodec().validate(viewModel.profile) == nil else {
            saveStatus = "Invalid profile"
            return
        }
        guard viewModel.saveProfile() else { saveStatus = "Unable to save"; return }
        lastSavedProfile = viewModel.profile
        saveStatus = "Saved"
        savedStatusTask?.cancel()
        savedStatusTask = Task { @MainActor in
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            guard !Task.isCancelled, saveStatus == "Saved" else { return }
            saveStatus = ""
        }
        #if DEBUG || CROSSPATH_BETA || CROSSPATH_PRODUCTION_NETWORKING
        if authentication.profileSyncEnabled {
            pendingCloudProfile = viewModel.profile
            if cloudTask == nil {
                cloudTask = Task { @MainActor in
                    defer { cloudTask = nil }
                    while let profile = pendingCloudProfile {
                        pendingCloudProfile = nil
                        await authentication.syncProfile(profile)
                    }
                }
            }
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

            VStack(alignment: .leading, spacing: 6) {
                Text("Your profile must fit within the Bluetooth sharing limit.")
                Text(BluetoothProfileCodec().validate(viewModel.profile) ?? "Valid changes are saved automatically.")
                if saveStatus == "Unable to save" {
                    Button("Retry saving") { persistChanges() }
                }
            }
        }
    }
}
