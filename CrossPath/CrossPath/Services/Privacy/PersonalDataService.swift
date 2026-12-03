import Foundation
import UserNotifications

@MainActor final class PersonalDataService {
    // Separate from exported/deleted crosspath.* preferences.
    static let resetMarker = "CrossPath.reset.pending.v1"
    static func resetPending(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: resetMarker)
    }
    func beginReset() { defaults.set(true, forKey: Self.resetMarker) }
    private let defaults: UserDefaults
    private let root: URL
    init(defaults: UserDefaults = .standard, root: URL? = nil) throws {
        self.defaults = defaults
        self.root = try root ?? FileManager.default.url(for: .applicationSupportDirectory,
            in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("CrossPath", isDirectory: true)
    }
    private var keys: [String] {
        defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix("crosspath.") }.sorted()
    }
    private var directories: [URL] {
        ["Connections", "TrustedPeers", "Chats", "Contacts"].map { root.appendingPathComponent($0, isDirectory: true) }
    }
    // Property-list encoding preserves Data values without guessing their schema.
    func exportData() throws -> Data {
        var values: [String: Any] = [:]
        for key in keys { values[key] = defaults.object(forKey: key) }
        var files: [String: Data] = [:]
        for directory in directories {
            guard FileManager.default.fileExists(atPath: directory.path) else { continue }
            for file in try FileManager.default.contentsOfDirectory(at: directory,
                includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey]) {
                let attributes = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                guard attributes.isRegularFile == true, attributes.isSymbolicLink != true,
                      file.pathExtension == "json" else { continue }
                files[directory.lastPathComponent + "/" + file.lastPathComponent] = try Data(contentsOf: file)
            }
        }
        return try PropertyListSerialization.data(fromPropertyList: ["version": 1,
            "exportedAt": Date(), "preferences": values, "files": files], format: .xml, options: 0)
    }
    // Call only after stopping all writers. Errors are surfaced; deletion is not atomic.
    func deleteStoredData(deleteKeys: () throws -> Void) throws {
        beginReset()
        try deleteKeys()
        for directory in directories where FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
        for key in keys { defaults.removeObject(forKey: key) }
        defaults.removeObject(forKey: Self.resetMarker)
    }
}
