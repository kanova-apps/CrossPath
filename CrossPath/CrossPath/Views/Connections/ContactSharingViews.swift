import SwiftUI

struct ContactSettingsView: View {
    @EnvironmentObject private var model: DiscoveryViewModel
    @State private var card = ContactCard()
    @State private var status = ""
    var body: some View {
        Form {
            Section("Private contact details") {
                TextField("Email", text: $card.email).keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
                TextField("Phone (+country code)", text: $card.phone).keyboardType(.phonePad)
                TextField("LinkedIn profile slug", text: $card.linkedIn).textInputAutocapitalization(.never).autocorrectionDisabled()
                TextField("WhatsApp (+country code)", text: $card.whatsApp).keyboardType(.phonePad)
            }
            Section {
                Button("Save privately") {
                    do { try model.saveContactCard(card); status = "Saved on this device." }
                    catch { status = "Unable to save contact details." }
                }.disabled(!card.isValid)
                Text("Nothing is shared automatically. Choose individual fields when sharing with a connected person. LinkedIn requires the part after /in/.").font(.footnote)
                if !status.isEmpty { Text(status) }
            }
        }.navigationTitle("My contact details").onAppear { card = model.contactCard() }
    }
}

struct ConnectedContactView: View {
    @EnvironmentObject private var model: DiscoveryViewModel
    let peer: UUID
    @State private var email = false
    @State private var phone = false
    @State private var linkedIn = false
    @State private var whatsApp = false
    @State private var confirm = false
    @State private var status = ""
    private var selected: ContactCard {
        let own = model.contactCard()
        return ContactCard(email: email ? own.email : "", phone: phone ? own.phone : "", linkedIn: linkedIn ? own.linkedIn : "", whatsApp: whatsApp ? own.whatsApp : "")
    }
    var body: some View {
        Form {
            if let connection = model.connectionSnapshot.connected.first(where: { $0.remoteProfileID == peer }) {
                Section {
                    HStack {
                        ConnectionPersonRow(profile: connection.profile)
                        Spacer()
                        ProfileSafetyMenu(profile: connection.profile)
                    }
                }
                Section("Received contact details") {
                    let card = model.contactCard(for: peer)
                    if card.isEmpty { Text("No contact details received yet.") }
                    if let url = card.emailURL { Link(card.email, destination: url) }
                    if let url = card.phoneURL { Link(destination: url) { Label("Call " + card.phone, systemImage: "phone") } }
                    if let url = card.smsURL { Link(destination: url) { Label("Text Message", systemImage: "message") } }
                    if let url = card.linkedInURL { Link("LinkedIn: " + card.linkedIn, destination: url) }
                    if let url = card.whatsAppURL { Link("WhatsApp: " + card.whatsApp, destination: url) }
                    if !card.isEmpty { Button("Forget received details", role: .destructive) { model.forgetContact(peer) } }
                }
                Section("Share my details") {
                    let own = model.contactCard()
                    NavigationLink("Edit my contact details") { ContactSettingsView() }
                    if !own.email.isEmpty { Toggle("Email: " + own.email, isOn: $email) }
                    if !own.phone.isEmpty { Toggle("Phone: " + own.phone, isOn: $phone) }
                    if !own.linkedIn.isEmpty { Toggle("LinkedIn: " + own.linkedIn, isOn: $linkedIn) }
                    if !own.whatsApp.isEmpty { Toggle("WhatsApp: " + own.whatsApp, isOn: $whatsApp) }
                    Button("Share selected details") { confirm = true }.disabled(selected.isEmpty)
                    Text("Both people must be nearby with discovery active. Shared details cannot be recalled. Receiving a card does not share yours.").font(.footnote)
                    if !status.isEmpty { Text(status) }
                }
            } else { Text("Connection unavailable.") }
        }.navigationTitle("Connected profile")
            .confirmationDialog("Share selected contact details?", isPresented: $confirm, titleVisibility: .visible) {
                Button("Share") {
                    do { try model.shareContact(selected, with: peer); status = "Queued for Bluetooth transfer. Ask the recipient to confirm receipt."; email = false; phone = false; linkedIn = false; whatsApp = false }
                    catch { status = "Unable to queue. Ensure both devices are nearby, connected and discovering, then retry." }
                }
            }
    }
}
