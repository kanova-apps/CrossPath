import SwiftUI
import CoreBluetooth

struct BluetoothChatView: View {
    @EnvironmentObject private var viewModel: DiscoveryViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let connection: Connection
    @State private var showContacts = false
    @State private var showReport = false
    @State private var confirmDelete = false
    @State private var confirmBlock = false
    @State private var draft = ""
    @State private var actionError: String?
    private var peer: UUID { connection.remoteProfileID }
    private var request: UUID { connection.requestID }
    private var authorized: Bool {
        viewModel.connectionSnapshot.connected.contains {
            $0.remoteProfileID == peer && $0.requestID == request && $0.localProfileID == connection.localProfileID
        } && !viewModel.isBlocked(peer) && NetworkingBuildConfiguration.encryptedConnectionsEnabled
    }
    private var entries: [BluetoothChatEntry] {
        viewModel.chatEntries(peer: peer, request: request)
    }
    private var validDraft: Bool {
        let message = BluetoothChatMessage(requestID: request, senderID: connection.localProfileID, recipientID: peer, text: draft)
        return (try? message.encode()) != nil
    }
    var body: some View {
        VStack(spacing: 0) {
            Label("Secure Chat", systemImage: "lock.shield.fill")
                .font(.caption.weight(.semibold)).foregroundStyle(CrossPathTheme.accent)
                .padding(.horizontal, 12).padding(.vertical, 5)
                .background(CrossPathTheme.accent.opacity(0.10), in: Capsule()).padding(.top, 8)
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                Text(deliveryStatus)
                    .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(8)
            }
            if !authorized {
                ContentUnavailableView("Conversation unavailable", systemImage: "lock", description: Text("An accepted connection is required."))
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 14) {
                            if entries.isEmpty {
                                VStack(spacing: 8) {
                                    Image(systemName: "bubble.left.and.bubble.right")
                                        .font(.largeTitle).foregroundStyle(CrossPathTheme.accent)
                                    Text("Say hello!").font(.headline)
                                    Text("Messages are delivered when both devices can communicate over Bluetooth or Wi-Fi.")
                                        .font(.subheadline).foregroundStyle(.secondary)
                                        .multilineTextAlignment(.center)
                                }.frame(maxWidth: .infinity).padding()
                            }
                            ForEach(entries) { entry in bubble(entry).id(entry.id) }
                        }.padding()
                    }
                    .defaultScrollAnchor(.bottom)
                    .background(CrossPathTheme.background)
                    .onChange(of: entries.last?.id) { _, id in
                        if let id { withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { proxy.scrollTo(id, anchor: .bottom) } }
                    }
                }
                let card = viewModel.contactCard(for: peer)
                if !card.isEmpty {
                    HStack {
                        Button { showContacts = true } label: {
                            Label("Shared contact", systemImage: "person.crop.rectangle")
                        }
                        Spacer()
                        if let url = card.smsURL {
                            Link(destination: url) { Label("Text", systemImage: "message") }
                        }
                    }.font(.subheadline).padding(.horizontal).padding(.vertical, 8)
                }
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    if let error = actionError ?? viewModel.chatError {
                        Text(error).font(.caption).foregroundStyle(.red)
                    }
                    HStack(alignment: .bottom) {
                        Button { showContacts = true } label: {
                            Image(systemName: "plus.circle").font(.title2)
                                .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                        }.accessibilityLabel("Share or view contact details")
                        TextField("Message", text: $draft, axis: .vertical)
                            .lineLimit(1...4)
                            .textFieldStyle(.plain)
                            .padding(.horizontal, 14).padding(.vertical, 12)
                            .background(CrossPathTheme.background, in: RoundedRectangle(cornerRadius: 22))
                        Button(action: send) {
                            Image(systemName: "arrow.up.circle.fill").font(.largeTitle)
                                .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                        }.disabled(!validDraft).accessibilityLabel("Send message")
                    }
                    if !draft.isEmpty {
                        Text("\(draft.utf8.count)/\(BluetoothChatMessage.maximumTextBytes) bytes")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    if !draft.isEmpty && !validDraft {
                        Text(ContentModerationService.allows(draft) ? "Message is empty or exceeds the encoded message payload limit." : "Please revise your message to follow our community guidelines.").font(.caption2).foregroundStyle(.secondary)
                    }
                }.padding(CrossPathTheme.Spacing.lg)
                    .background(CrossPathTheme.surface)
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .navigationTitle(connection.profile.name)
        .navigationBarTitleDisplayMode(.inline)
        .tint(CrossPathTheme.accent)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Report user", systemImage: "flag") { showReport = true }
                    Button("Delete local conversation", role: .destructive) { CrossPathHaptics.warning(); confirmDelete = true }
                    Button("Block person", role: .destructive) { CrossPathHaptics.warning(); confirmBlock = true }
                } label: { Image(systemName: "ellipsis.circle") }
                .accessibilityLabel("Conversation options")
                .disabled(!authorized)
            }
        }
        .alert("Delete conversation?", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive) {
                do { try viewModel.deleteChat(peer: peer, request: request); draft = ""; actionError = nil }
                catch { actionError = error.localizedDescription }
            }
            Button("Cancel", role: .cancel) {}
        } message: { Text("Deletes local messages and queued retries. It does not delete the other person's copy or shared contact details.") }
        .alert("Block this person?", isPresented: $confirmBlock) {
            Button("Block", role: .destructive) {
                if viewModel.blockProfile(connection.profile) { draft = ""; showContacts = false }
                else { actionError = "Unable to block this person." }
            }
            Button("Cancel", role: .cancel) {}
        } message: { Text("Stops future communication and attempts to remove local chat and received contact details. Previously shared information cannot be recalled.") }
        .sheet(isPresented: $showReport) {
            NavigationStack { ReportUserView(profile: connection.profile, source: "bluetooth") }
                .environmentObject(viewModel)
        }
        .sheet(isPresented: $showContacts) {
            NavigationStack {
                if authorized {
                    ConnectedContactView(peer: peer)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { showContacts = false }
                            }
                        }
                } else {
                    ContentUnavailableView("Connection unavailable", systemImage: "lock")
                }
            }
        }
        .onChange(of: authorized) { _, allowed in
            if !allowed { showContacts = false; draft = "" }
        }
        .onAppear { viewModel.openChat(peer: peer, request: request) }
        .onDisappear { viewModel.closeChat(request: request) }
        .onChange(of: entries.last?.id) { _, _ in
            viewModel.markChatRead(peer: peer, request: request)
        }
    }
    private var deliveryStatus: String {
        if !viewModel.isDiscovering { return "Start discovery on both devices to deliver queued messages." }
        if viewModel.isBluetoothChatReady(peer: peer, request: request) { return "Connected nearby · Bluetooth" }
        if viewModel.isWiFiChatReady(peer: peer, request: request) { return "Connected nearby · Wi-Fi" }
        return "Waiting for a secure local connection. Messages will queue."
    }
    private func send() {
        guard authorized, validDraft else { return }
        do {
            try viewModel.sendChatText(draft, peer: peer, request: request)
            CrossPathHaptics.queued()
            draft = ""; actionError = nil
        } catch { actionError = error.localizedDescription }
    }
    private func bubble(_ entry: BluetoothChatEntry) -> some View {
        let outgoing = entry.message.senderID == connection.localProfileID
        return HStack {
            if outgoing { Spacer(minLength: 44) }
            VStack(alignment: outgoing ? .trailing : .leading, spacing: 4) {
                Text(ContentModerationService.displayText(entry.message.text ?? ""))
                    .foregroundStyle(outgoing ? Color.white : Color.primary)
                    .padding(12)
                    .background(outgoing ? CrossPathTheme.accent : CrossPathTheme.surface, in: RoundedRectangle(cornerRadius: 20))
                    .textSelection(.enabled)
                Text(entry.message.createdAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption2).foregroundStyle(.secondary)
                if outgoing {
                    Label(status(entry.status), systemImage: statusIcon(entry.status))
                        .font(.caption).foregroundStyle(Color.secondary)
                    if entry.status == .failed {
                        Button("Retry") {
                            do { try viewModel.retryChat(entry.id, peer: peer, request: request); CrossPathHaptics.selection(); actionError = nil }
                            catch { actionError = error.localizedDescription }
                        }.font(.caption)
                            .frame(minHeight: 44)
                    }
                }
            }
            if !outgoing { Spacer(minLength: 44) }
        }
    }
    private func statusIcon(_ status: BluetoothChatDeliveryStatus) -> String {
        switch status {
        case .queued: "clock"
        case .awaitingAcknowledgment: "arrow.up.circle"
        case .delivered: "checkmark.circle.fill"
        case .failed: "exclamationmark.circle"
        case .received: "arrow.down.circle"
        }
    }
    private func status(_ status: BluetoothChatDeliveryStatus) -> String {
        switch status {
        case .queued: "Queued"
        case .awaitingAcknowledgment: "Awaiting delivery"
        case .delivered: "Delivered"
        case .failed: "Delivery unconfirmed"
        case .received: "Received"
        }
    }
}
