import Foundation

@MainActor final class ContactCardStore {
    private let defaults: UserDefaults
    private let directory: URL
    private let localID: UUID
    init(localID: UUID, defaults: UserDefaults = .standard, root: URL? = nil) throws {
        self.localID = localID
        self.defaults = defaults
        self.directory = try (root ?? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true).appendingPathComponent("CrossPath", isDirectory: true)).appendingPathComponent("Contacts", isDirectory: true)
    }
    private func name(_ peer: UUID?) -> String { localID.uuidString + "." + (peer?.uuidString ?? "own") }
    private func key(_ peer: UUID?) -> String { "crosspath.contacts." + name(peer) }
    private func file(_ peer: UUID?) -> URL { directory.appendingPathComponent(name(peer) + ".json") }
    private func decode(_ data: Data) throws -> ContactCard {
        let card = try JSONDecoder().decode(ContactCard.self, from: data)
        guard card.isValid else { throw CocoaError(.coderInvalidValue) }
        return card
    }
    func load(peer: UUID? = nil) throws -> ContactCard {
        do {
            let card = try decode(Data(contentsOf: file(peer)))
            defaults.removeObject(forKey: key(peer))
            return card
        } catch let error as NSError where error.domain == NSCocoaErrorDomain && error.code == NSFileReadNoSuchFileError {
            guard let data = defaults.data(forKey: key(peer)) else { return ContactCard() }
            let card = try decode(data)
            try save(card, peer: peer)
            return card
        }
    }
    func save(_ card: ContactCard, peer: UUID? = nil) throws {
        guard card.isValid else { throw CocoaError(.coderInvalidValue) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        #if os(iOS)
        try JSONEncoder().encode(card).write(to: file(peer), options: [.atomic, .completeFileProtection])
        #else
        try JSONEncoder().encode(card).write(to: file(peer), options: .atomic)
        #endif
        defaults.removeObject(forKey: key(peer))
    }
    func delete(peer: UUID) throws {
        defaults.removeObject(forKey: key(peer))
        do { try FileManager.default.removeItem(at: file(peer)) }
        catch let error as NSError where error.domain == NSCocoaErrorDomain && error.code == NSFileNoSuchFileError { }
    }
}
