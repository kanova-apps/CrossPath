import SwiftUI

struct NotificationSettingsView: View {
    @ObservedObject var service: SmartNotificationService
    var body: some View {
        Form {
            Section {
                CrossPathCard {
                    VStack(alignment: .leading, spacing: CrossPathTheme.Spacing.sm) {
                        Image(systemName: "bell.badge")
                            .font(.title2)
                            .foregroundStyle(CrossPathTheme.accent)
                            .accessibilityHidden(true)
                        CrossPathSectionHeader(title: "Notifications", subtitle: "Choose which networking and chat alerts you receive.")
                    }
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            Section("Permission") {
                Text(service.authorization)
                Button("Allow notifications") { Task { await service.requestPermission() } }
                Toggle("Enable notifications", isOn: $service.preferences.enabled)
            }
            Section("Smart alerts") {
                Toggle("High compatibility matches", isOn: $service.preferences.matches)
                Stepper("Minimum score: \(service.preferences.minimumScore)%", value: $service.preferences.minimumScore, in: 60...100, step: 5)
                Toggle("Networking opportunities", isOn: $service.preferences.goals)
                Toggle("Incoming connection requests", isOn: $service.preferences.requests)
                Toggle("Chat messages", isOn: Binding(
                    get: { service.preferences.chatMessages ?? false },
                    set: { service.preferences.chatMessages = $0 }
                ))
                Picker("Repeat cooldown", selection: $service.preferences.cooldownMinutes) {
                    Text("30 minutes").tag(30)
                    Text("1 hour").tag(60)
                    Text("6 hours").tag(360)
                    Text("24 hours").tag(1440)
                }
            }.disabled(!service.preferences.enabled)
            Section { Text("Alerts are generated only while CrossPath processes discovery or connection events. Online alerts require CrossPath to be open; remote push is not enabled. Notification text does not include profile details.").font(.footnote) }
        }
        .navigationTitle("Notifications")
        .tint(CrossPathTheme.accent)
        .task { await service.refreshAuthorization() }
    }
}
