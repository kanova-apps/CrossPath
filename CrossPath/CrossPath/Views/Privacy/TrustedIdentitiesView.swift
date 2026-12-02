import SwiftUI

struct TrustedIdentitiesView: View {
    @EnvironmentObject private var viewModel: DiscoveryViewModel
    @State private var peers: [TrustedPeerIdentity] = []
    @State private var selected: TrustedPeerIdentity?
    @State private var enteredFingerprint = ""
    @State private var error = ""
    @State private var revokeID: UUID?
    @State private var confirmRevoke = false

    var body: some View {
        List {
            Section {
                Text("Pinned keys prove continuity, not a person's identity. Compare fingerprints through an independent channel before confirming. Revoking verification retains the pinned key and does not block the peer.")
                    .font(.footnote)
                Button("Refresh identities") { reload() }
                if !error.isEmpty { Text(error).foregroundStyle(.red) }
            }
            Section("Known identities") {
                if peers.isEmpty { Text("No pinned identities") }
                ForEach(peers, id: \.profileID) { peer in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(peer.profileID.uuidString).font(.caption)
                        Text(peer.independentlyVerifiedAt == nil ? "Pinned — unverified" : "Independently confirmed")
                            .font(.subheadline)
                        Text(peer.fingerprint).font(.caption.monospaced()).textSelection(.enabled)
                        if peer.independentlyVerifiedAt == nil {
                            Button("Confirm fingerprint") {
                                enteredFingerprint = ""
                                selected = peer
                            }
                        } else {
                            Button("Revoke verification", role: .destructive) {
                                revokeID = peer.profileID
                                confirmRevoke = true
                            }
                        }
                    }.buttonStyle(.borderless)
                }
            }
        }
        .navigationTitle("Trusted identities")
        .onAppear { reload() }
        .sheet(isPresented: Binding(get: { selected != nil }, set: { if !$0 { selected = nil } })) {
            NavigationStack {
                Form {
                    Text("Enter the fingerprint obtained independently from the other device. Do not copy the fingerprint shown in this list.")
                    TextField("64-character fingerprint", text: $enteredFingerprint)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    Button("Confirm") {
                        guard let peer = selected else { return }
                        mutate { store in
                            try store.confirmFingerprint(enteredFingerprint.trimmingCharacters(in: .whitespacesAndNewlines), for: peer.profileID)
                        }
                        selected = nil
                    }
                    Button("Cancel", role: .cancel) { selected = nil }
                }.navigationTitle("Verify fingerprint")
            }
        }
        .confirmationDialog("Revoke independent verification?", isPresented: $confirmRevoke, titleVisibility: .visible) {
            Button("Revoke verification", role: .destructive) {
                guard let id = revokeID else { return }
                mutate { try $0.revokeVerification(for: id) }
                revokeID = nil
            }
        }
    }

    private func reload() {
        do {
            peers = try TrustedPeerStore(localProfileID: viewModel.profile.id).identities
            error = ""
        } catch { peers = []; self.error = "Unable to load trusted identities: \(error)" }
    }

    private func mutate(_ action: (TrustedPeerStore) throws -> Void) {
        // End active sessions before modifying persisted trust. Reopen the store
        // after stopping discovery to avoid writing a stale snapshot.
        viewModel.stopDiscovery()
        do {
            let store = try TrustedPeerStore(localProfileID: viewModel.profile.id)
            try action(store)
            reload()
        } catch { self.error = "Trust update failed: \(error)" }
    }
}
