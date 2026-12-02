import SwiftUI
import CoreImage.CIFilterBuiltins
import UIKit
import VisionKit
import AVFoundation

struct EventModeView: View {
    @EnvironmentObject private var viewModel: DiscoveryViewModel
    @State private var name = ""
    @State private var category: EventCategory = .technology
    @State private var hours = 4
    @State private var objectives: Set<NetworkingGoal> = []
    @State private var invitation = ""
    @State private var preview: NetworkingEvent?
    @State private var scanning = false
    @State private var error: String?
    @State private var confirmEnd = false
    @State private var confirmClear = false

    var body: some View {
        Form {
            if let event = viewModel.activeEvent {
                Section("Active event") {
                    Text(event.name).font(.headline)
                    Text(event.category.title)
                    Text("Ends \(event.endsAt.formatted(date: .abbreviated, time: .shortened))")
                    Text("Nearby participants: \(viewModel.nearbyUsers.count)")
                    Text("Strong matches: \(viewModel.nearbyUsers.filter { $0.matchScore >= 75 }.count)")
                    Text("Only nearby profiles claiming this event are shown. Membership is not verified.").font(.footnote)
                    if !viewModel.eventObjectives.isEmpty {
                        Text("Objectives: " + viewModel.eventObjectives.map(\.title).joined(separator: ", "))
                    }
                    if let text = try? EventInvitationCodec.encode(event) {
                        if let image = qr(text) {
                            Image(uiImage: image).interpolation(.none).resizable().scaledToFit()
                                .padding(20).background(.white).accessibilityLabel("Event invitation QR code")
                        }
                        ShareLink(item: text) { Label("Share invitation", systemImage: "square.and.arrow.up") }
                    }
                    Button("End event", role: .destructive) { confirmEnd = true }
                }
            } else {
                Section("Create event") {
                    TextField("Event name", text: $name)
                    Picker("Category", selection: $category) {
                        ForEach(EventCategory.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("Duration", selection: $hours) {
                        ForEach([1, 2, 4, 8, 24], id: \.self) { Text("\($0) hours").tag($0) }
                    }
                    Button("Create and join") {
                        let now = Date.now
                        join(.init(id: UUID(), name: name.trimmingCharacters(in: .whitespacesAndNewlines), category: category, startsAt: now, endsAt: now.addingTimeInterval(Double(hours) * 3600)))
                    }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                Section("Join event") {
                    TextField("Paste invitation", text: $invitation, axis: .vertical)
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                    Button("Preview invitation") { inspect(invitation) }
                    Button("Scan invitation QR") { openScanner() }
                    if let preview {
                        Text(preview.name).font(.headline)
                        Text(preview.category.title)
                        Text(preview.endsAt.formatted(date: .abbreviated, time: .shortened))
                        Button("Join this event") { join(preview) }
                    }
                    Text("Invitations are shareable and not authenticated. Join only events you recognize.").font(.footnote)
                }
                Section("Event objectives (up to five)") {
                    Text("Leave empty to use your existing networking goals.").font(.footnote)
                    ForEach(NetworkingGoal.allCases) { goal in
                        Toggle(goal.title, isOn: Binding(get: { objectives.contains(goal) }, set: { value in
                            if value && objectives.count < 5 { objectives.insert(goal) }
                            else if !value { objectives.remove(goal) }
                        })).disabled(objectives.count >= 5 && !objectives.contains(goal))
                    }
                }
            }
            Section("Event history") {
                if viewModel.eventHistory.isEmpty { Text("No completed events") }
                ForEach(Array(viewModel.eventHistory.enumerated()), id: \.offset) { _, summary in
                    VStack(alignment: .leading) {
                        Text(summary.event.name).font(.headline)
                        Text(summary.endedAt.formatted(date: .abbreviated, time: .shortened))
                        Text("\(summary.discoveredCount) discovered · \(summary.strongMatchCount) strong matches · \(summary.localConnectionCount) local connections")
                            .font(.caption)
                    }
                }
                if !viewModel.eventHistory.isEmpty { Button("Clear event history", role: .destructive) { confirmClear = true } }
            }
        }
        .navigationTitle("Event Networking")
        .onAppear { viewModel.validateEvent(); viewModel.loadEventHistory() }
        .sheet(isPresented: $scanning) {
            NavigationStack {
                NetworkingCardScanner(onCode: { value in scanning = false; inspect(value) }, onError: { value in scanning = false; error = value })
                    .navigationTitle("Scan invitation")
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { scanning = false } } }
            }
        }
        .alert("Event Networking", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
        .confirmationDialog("End this event?", isPresented: $confirmEnd) {
            Button("End event", role: .destructive) { viewModel.endEvent() }
        }
        .confirmationDialog("Delete event history?", isPresented: $confirmClear) {
            Button("Clear history", role: .destructive) { viewModel.clearEventHistory() }
        }
    }
    private func join(_ event: NetworkingEvent) {
        do { try viewModel.joinEvent(event, objectives: NetworkingGoal.allCases.filter { objectives.contains($0) }); preview = nil }
        catch { self.error = error.localizedDescription }
    }
    private func inspect(_ text: String) {
        preview = nil
        do { preview = try EventInvitationCodec.decode(text.trimmingCharacters(in: .whitespacesAndNewlines)) }
        catch { self.error = error.localizedDescription }
    }
    private func openScanner() {
        guard DataScannerViewController.isSupported else { error = "Scanner unsupported. Paste invitation text instead."; return }
        Task { @MainActor in
            let allowed = await AVCaptureDevice.requestAccess(for: .video)
            guard allowed, DataScannerViewController.isAvailable else { error = "Camera unavailable. Paste invitation text instead."; return }
            scanning = true
        }
    }
    private func qr(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        guard let cg = CIContext().createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}
