import Foundation

nonisolated struct ContactCard: Codable, Equatable, Sendable {
    var email = ""
    var phone = ""
    var linkedIn = ""
    var whatsApp = ""
    var isEmpty: Bool { email.isEmpty && phone.isEmpty && linkedIn.isEmpty && whatsApp.isEmpty }
    static func validPhone(_ value: String) -> Bool {
        value.isEmpty || (value.first == "+" && (8...15).contains(value.dropFirst().count) && value.dropFirst().utf8.allSatisfy { (48...57).contains($0) })
    }
    var isValid: Bool {
        let parts = email.split(separator: "@", omittingEmptySubsequences: false)
        let emailOK = email.isEmpty || (email.utf8.count <= 100 && parts.count == 2 && !parts[0].isEmpty && parts[1].contains(".") && email.utf8.allSatisfy { (33...126).contains($0) } && !email.contains(where: { "?&#%/\\".contains($0) }))
        let linkedOK = linkedIn.isEmpty || (linkedIn.utf8.count <= 80 && linkedIn.utf8.allSatisfy { (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0 == 45 || $0 == 95 })
        return emailOK && linkedOK && Self.validPhone(phone) && Self.validPhone(whatsApp)
    }
    var emailURL: URL? { guard isValid, !email.isEmpty else { return nil }; var c = URLComponents(); c.scheme = "mailto"; c.path = email; return c.url }
    var smsURL: URL? { isValid && !phone.isEmpty ? URL(string: "sms:" + phone) : nil }
    var phoneURL: URL? { isValid && !phone.isEmpty ? URL(string: "tel:" + phone) : nil }
    var linkedInURL: URL? { isValid && !linkedIn.isEmpty ? URL(string: "https://www.linkedin.com/in/" + linkedIn) : nil }
    var whatsAppURL: URL? { isValid && !whatsApp.isEmpty ? URL(string: "https://wa.me/" + whatsApp.dropFirst()) : nil }
}

nonisolated struct ContactExchange: Codable, Equatable, Sendable {
    let requestID: UUID
    let card: ContactCard
    func encode() throws -> Data {
        guard card.isValid, !card.isEmpty else { throw CocoaError(.coderInvalidValue) }
        let data = try JSONEncoder().encode(self)
        guard data.count <= 511 else { throw CocoaError(.coderInvalidValue) }
        return data
    }
    static func decode(_ data: Data) throws -> Self {
        guard data.count <= 511 else { throw CocoaError(.coderInvalidValue) }
        let value = try JSONDecoder().decode(Self.self, from: data)
        guard value.card.isValid, !value.card.isEmpty else { throw CocoaError(.coderInvalidValue) }
        return value
    }
}
