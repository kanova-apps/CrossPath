import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

struct PersonalDataManagementView: View {
    @EnvironmentObject private var viewModel: DiscoveryViewModel
    @State private var document: PersonalDataDocument?
    @State private var exporting = false
    @State private var confirm = false
    @State private var message = ""
    @State private var confirmReportingDeletion = false
    @State private var deletingReportingAccount = false
    var body: some View {
        Form {
            Section("Export") {
                Button("Export local data") {
                    do { document = PersonalDataDocument(data: try viewModel.exportPersonalData()); exporting = true }
                    catch { message = error.localizedDescription }
                }.disabled(viewModel.personalDataResetInProgress)
                Text("Exports saved records and preferences as a property list. Contains personal information, including saved peer records. Private signing keys are excluded. Discovery stops during export.")
            }
            Section("Delete") {
                Button("Delete all local data", role: .destructive) { confirm = true }
                Text("Deletes saved profile, activity, connections, trusted peers and signing keys. Previously shared information, exported copies, online safety reports and reporting credentials are not deleted. Use the separate online reporting account deletion option or contact support. Close and reopen the app after reset.")
            }
            Section("Online reporting data") {
                Button("Delete online reporting account", role: .destructive) { confirmReportingDeletion = true }
                    .disabled(deletingReportingAccount)
                if deletingReportingAccount { ProgressView("Deleting reporting account…") }
                NavigationLink("Request reporting-data deletion") {
                    CrossPathSupportView(privacyRequest: true)
                }
                Text("Online reports and their authentication records are separate from local profile data. Deleting the reporting account removes its authentication and local credentials after confirmation. Safety reports may be retained for safety or legal purposes. Contact support for requests about retained reports.")
                    .font(.footnote)
            }
            if !message.isEmpty { Text(message) }
        }
        .navigationTitle("Personal data")
        .fileExporter(isPresented: $exporting, document: document, contentType: .propertyList,
                      defaultFilename: "CrossPath-Data") { result in
            document = nil
            if case .failure(let error) = result { message = error.localizedDescription }
        }
        .confirmationDialog("Delete online reporting account?", isPresented: $confirmReportingDeletion, titleVisibility: .visible) {
            Button("Delete reporting account", role: .destructive) {
                deletingReportingAccount = true
                Task { @MainActor in
                    defer { deletingReportingAccount = false }
                    do {
                        try await SafetyReportingService.shared.deleteReportingAccount()
                        message = "Reporting account removed or no local reporting account exists. Retained safety reports are not deleted by this action."
                    } catch {
                        message = "Reporting account deletion not confirmed. Retry or contact support. \(error.localizedDescription)"
                    }
                }
            }
        } message: {
            Text("This removes the reporting login and local reporting credentials. Safety reports may be retained. Local profile data is not affected.")
        }
        .confirmationDialog("Permanently delete local data?", isPresented: $confirm, titleVisibility: .visible) {
            Button("Delete local data", role: .destructive) {
                do {
                    try viewModel.deletePersonalData()
                    UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
                    UNUserNotificationCenter.current().removeAllDeliveredNotifications()
                    message = "Local data deleted. Close and reopen CrossPath."
                } catch { message = "Deletion incomplete. Retry before restarting: \(error.localizedDescription)" }
            }
        }
    }
}

struct PersonalDataDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.propertyList] }
    let data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
