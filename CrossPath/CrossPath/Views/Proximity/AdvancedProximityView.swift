import SwiftUI
import Combine
import NearbyInteraction
import CoreNFC
import CoreImage.CIFilterBuiltins
import UIKit

// Development-only manual token exchange. Never treat a token as account identity.
@MainActor final class PrecisionSession: NSObject, ObservableObject, NISessionDelegate {
    @Published private(set) var token = ""
    @Published private(set) var status = "Not started"
    @Published private(set) var distance: Float?
    private var session: NISession?
    static var supported: Bool { NISession.deviceCapabilities.supportsPreciseDistanceMeasurement }
    func start() {
        stop()
        guard Self.supported else { status = "Precision ranging unavailable"; return }
        let s = NISession(); s.delegate = self; session = s
        do {
            guard let local = s.discoveryToken else { throw CocoaError(.coderInvalidValue) }
            token = try NSKeyedArchiver.archivedData(withRootObject: local, requiringSecureCoding: true).base64EncodedString()
            status = "Exchange tokens with a consenting nearby peer"
        } catch { stop(); status = "Could not create token" }
    }
    func connect(_ input: String) {
        guard let session, input.utf8.count <= 16384, let data = Data(base64Encoded: input.trimmingCharacters(in: .whitespacesAndNewlines)), let peer = try? NSKeyedUnarchiver.unarchivedObject(ofClass: NIDiscoveryToken.self, from: data), peer != session.discoveryToken else { status = "Invalid peer token"; return }
        distance = nil; session.run(NINearbyPeerConfiguration(peerToken: peer)); status = "Ranging…"
    }
    func stop() { let old = session; session = nil; old?.invalidate(); token = ""; distance = nil; status = "Stopped" }
    func session(_ session: NISession, didUpdate nearbyObjects: [NINearbyObject]) { guard self.session === session else { return }; distance = nearbyObjects.first?.distance }
    func session(_ session: NISession, didRemove nearbyObjects: [NINearbyObject], reason: NINearbyObject.RemovalReason) { guard self.session === session else { return }; distance = nil; status = "Peer unavailable; restart both sessions" }
    func sessionWasSuspended(_ session: NISession) { guard self.session === session else { return }; distance = nil; status = "Suspended; restart both sessions" }
    func sessionSuspensionEnded(_ session: NISession) { guard self.session === session else { return }; stop() }
    func session(_ session: NISession, didInvalidateWith error: Error) { guard self.session === session else { return }; stop(); status = "Session ended" }
}

// Reads only NDEF text records; never opens URLs or imports profiles automatically.
final class CardTagReader: NSObject, ObservableObject, NFCNDEFReaderSessionDelegate {
    @Published private(set) var text = ""
    @Published private(set) var status = ""
    private var session: NFCNDEFReaderSession?
    func start() {
        guard session == nil, NFCNDEFReaderSession.readingAvailable else { return }
        text = ""; status = "Hold near an NDEF tag"
        let s = NFCNDEFReaderSession(delegate: self, queue: .main, invalidateAfterFirstRead: true)
        session = s; s.begin()
    }
    func stop() { let old = session; session = nil; old?.invalidate(); text = ""; status = "Stopped" }
    func readerSession(_ session: NFCNDEFReaderSession, didInvalidateWithError error: Error) { guard self.session === session else { return }; self.session = nil; if text.isEmpty { status = "NFC session ended" } }
    func readerSession(_ session: NFCNDEFReaderSession, didDetectNDEFs messages: [NFCNDEFMessage]) {
        guard self.session === session else { return }
        let values = messages.flatMap(\.records).compactMap { $0.wellKnownTypeTextPayload().0 }
        text = values.first { $0.utf8.count <= 1024 && $0.hasPrefix("crosspath:card:1:") } ?? ""
        status = text.isEmpty ? "No supported card found" : "Card found; verify in Networking Card"
    }
}

@MainActor struct AdvancedProximityView: View {
    @EnvironmentObject private var viewModel: DiscoveryViewModel
    @Environment(\.scenePhase) private var phase
    @StateObject private var precision = PrecisionSession()
    @StateObject private var reader = CardTagReader()
    @State private var peer = ""
    @State private var card = ""
    @State private var error = ""
    private var sharingAllowed: Bool { !viewModel.privacyHidden && !viewModel.verifiedOnlySharing }
    var body: some View {
        Form {
            Section("Precision proximity (experimental)") {
                Text(PrecisionSession.supported ? "Supported" : "Unavailable on this device")
                Text("Exchange tokens only with a consenting person you can verify directly. Distance is not identity verification.").font(.footnote)
                Button("Start precision session") { precision.start() }.disabled(!PrecisionSession.supported || !sharingAllowed)
                if !precision.token.isEmpty {
                    ShareLink(item: precision.token) { Text("Share temporary ranging token") }
                    TextField("Peer token", text: $peer, axis: .vertical).autocorrectionDisabled().textInputAutocapitalization(.never)
                    Button("Start ranging") { precision.connect(peer) }.disabled(peer.isEmpty || !sharingAllowed)
                }
                Text(precision.status)
                if let d = precision.distance { Text("Distance: \(d, specifier: "%.2f") m") }
                Button("Stop ranging") { precision.stop(); peer = "" }
            }
            Section("Signed networking card") {
                Button("Generate shareable card") { generate() }.disabled(!sharingAllowed)
                if sharingAllowed, !card.isEmpty {
                    ShareLink(item: card) { Text("Share signed card text") }
                    if let image = qrImage(card) { Image(uiImage: image).interpolation(.none).resizable().scaledToFit().padding(16).background(.white).accessibilityLabel("Signed card QR") }
                }
                NavigationLink("Open existing card scanner") { NetworkingCardView() }
            }
            Section("NFC tag import") {
                Button("Read NFC tag") { reader.start() }.disabled(!NFCNDEFReaderSession.readingAvailable)
                Text(reader.status)
                if !reader.text.isEmpty {
                    Button("Copy card for verification") { UIPasteboard.general.string = reader.text }
                    Text("Paste into Networking Card and verify the fingerprint before trusting.").font(.footnote)
                }
            }
            if !error.isEmpty { Text(error).foregroundStyle(.red) }
        }.navigationTitle("Advanced Proximity")
        .onDisappear { clear() }
        .onChange(of: phase) { _, value in if value != .active { clear() } }
        .onChange(of: viewModel.profileSharingPolicy) { _, _ in clear() }
        .onChange(of: sharingAllowed) { _, _ in clear() }
    }
    private func clear() { precision.stop(); reader.stop(); peer = ""; card = "" }
    private func generate() {
        card = ""; error = ""; guard sharingAllowed else { return }
        do { card = try NetworkingCardCodec().encode(viewModel.profileSharingPolicy.applying(to: viewModel.profile)) }
        catch { self.error = error.localizedDescription }
    }
    private func qrImage(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator(); filter.message = Data(text.utf8); filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)), let cg = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}
