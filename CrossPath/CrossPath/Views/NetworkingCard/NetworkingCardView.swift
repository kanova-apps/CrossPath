import SwiftUI
import CoreImage.CIFilterBuiltins
import UIKit
import VisionKit
import AVFoundation

struct NetworkingCardView: View {
    @EnvironmentObject private var viewModel: DiscoveryViewModel
    @State private var text = ""
    @State private var qr: UIImage?
    @State private var fingerprint = ""
    @State private var input = ""
    @State private var scanned: ScannedNetworkingCard?
    @State private var scanner = false
    @State private var message = ""
    @State private var verified = false
    @State private var showMessage = false

    var body: some View {
        Form {
            Section("My networking card") {
                Text("Shares your name, public identity and permitted profile fields. Availability and event participation are excluded. Anyone with a copy can read it.")
                    .font(.footnote)
                Button("Generate signed card") { generate() }.disabled(viewModel.verifiedOnlySharing || viewModel.privacyHidden)
                if let qr, !viewModel.verifiedOnlySharing, !viewModel.privacyHidden {
                    Image(uiImage: qr).interpolation(.none).resizable().scaledToFit()
                        .padding(16).background(.white)
                        .accessibilityLabel("Networking card QR code")
                    Text(fingerprint).font(.caption.monospaced()).textSelection(.enabled)
                    ShareLink(item: text) { Label("Share card text", systemImage: "square.and.arrow.up") }
                    if qr.pngData() != nil {
                        ShareLink(item: Image(uiImage: qr), preview: SharePreview("CrossPath QR", image: Image(uiImage: qr))) {
                            Label("Share QR image", systemImage: "qrcode")
                        }
                    }
                }
            }
            Section("Import a card") {
                Button("Scan QR code") { openScanner() }
                TextField("Paste CrossPath card text", text: $input, axis: .vertical)
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
                Button("Preview card") { inspect(input) }.disabled(input.isEmpty)
            }
            if let card = scanned {
                Section("Scanned profile") {
                    Text(card.profile.name).font(.headline)
                    Text(card.profile.profession)
                    Text(card.profile.bio)
                    Text(card.fingerprint).font(.caption.monospaced()).textSelection(.enabled)
                    Text("Signature valid. This does not verify a person's real-world identity. Compare the entire fingerprint directly with the owner before trusting it.").font(.footnote)
                    Toggle("I compared the fingerprint with the owner", isOn: $verified)
                    Button("Trust this key") { save(card, pin: true) }.disabled(!verified)
                    Button("Save to Favourites") { save(card, pin: false) }
                }
            }
        }
        .onChange(of: viewModel.profileSharingPolicy) { _, _ in clearGeneratedCard() }
        .onChange(of: viewModel.verifiedOnlySharing) { _, _ in clearGeneratedCard() }
        .onChange(of: viewModel.privacyHidden) { _, _ in clearGeneratedCard() }
        .navigationTitle("Networking Card")
        .sheet(isPresented: $scanner) {
            NavigationStack {
                NetworkingCardScanner(onCode: { value in
                    scanner = false
                    inspect(value)
                }, onError: { error in
                    scanner = false
                    report(error)
                })
                .navigationTitle("Scan card")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { scanner = false } } }
            }
        }
        .alert("Networking Card", isPresented: $showMessage) { Button("OK", role: .cancel) {} } message: { Text(message) }
    }

    private func clearGeneratedCard() { qr = nil; text = ""; fingerprint = "" }

    private func generate() {
        clearGeneratedCard()
        guard !viewModel.verifiedOnlySharing, !viewModel.privacyHidden else { return }
        do {
            let profile = viewModel.profileSharingPolicy.applying(to: viewModel.profile)
            let value = try NetworkingCardCodec().encode(profile)
            let filter = CIFilter.qrCodeGenerator()
            filter.message = Data(value.utf8)
            filter.correctionLevel = "M"
            guard let output = filter.outputImage else { throw NetworkingCardError.invalidCard }
            let scaled = output.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
            guard let cg = CIContext().createCGImage(scaled, from: scaled.extent) else { throw NetworkingCardError.invalidCard }
            fingerprint = try DeviceIdentityService().identity(for: profile.id).fingerprint
            text = value
            let size = CGSize(width: CGFloat(cg.width + 64), height: CGFloat(cg.height + 64))
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            format.opaque = true
            qr = UIGraphicsImageRenderer(size: size, format: format).image { context in
                UIColor.white.setFill()
                context.fill(CGRect(origin: .zero, size: size))
                UIImage(cgImage: cg).draw(in: CGRect(x: 32, y: 32, width: CGFloat(cg.width), height: CGFloat(cg.height)))
            }
        } catch { report(error.localizedDescription) }
    }

    private func inspect(_ value: String) {
        scanned = nil; verified = false
        do {
            let card = try NetworkingCardCodec().decode(value.trimmingCharacters(in: .whitespacesAndNewlines))
            try validate(card)
            scanned = card
        } catch { report(error.localizedDescription) }
    }

    private func validate(_ card: ScannedNetworkingCard) throws {
        guard card.profile.id != viewModel.profile.id, !viewModel.isBlocked(card.profile.id) else { throw NetworkingCardError.blockedOrSelf }
        let store = try TrustedPeerStore(localProfileID: viewModel.profile.id)
        if let existing = store.identity(for: card.profile.id), existing.publicKey != card.publicKey { throw NetworkingCardError.keyChanged }
    }

    private func save(_ card: ScannedNetworkingCard, pin: Bool) {
        do {
            try validate(card)
            if pin {
                guard verified else { return }
                viewModel.stopDiscovery()
                let store = try TrustedPeerStore(localProfileID: viewModel.profile.id)
                try store.pinVerifiedKey(card.publicKey, for: card.profile.id)
                try store.confirmFingerprint(card.fingerprint, for: card.profile.id)
                report("Fingerprint independently confirmed on this device.")
            } else if !viewModel.isFavourite(card.profile.id) {
                viewModel.toggleFavourite(FavouriteProfile(profile: card.profile, matchScore: 0, lastSeenAt: .now))
                if viewModel.isFavourite(card.profile.id) { report("Saved to Favourites.") }
            } else { report("Already in Favourites.") }
        } catch { report(error.localizedDescription) }
    }

    private func openScanner() {
        guard DataScannerViewController.isSupported else { report("Camera scanning is unsupported. Paste card text instead."); return }
        Task { @MainActor in
            let allowed = await AVCaptureDevice.requestAccess(for: .video)
            guard allowed, DataScannerViewController.isAvailable else { report("Camera unavailable. Check camera permission or paste card text."); return }
            scanner = true
        }
    }

    private func report(_ value: String) { message = value; showMessage = true }
}
