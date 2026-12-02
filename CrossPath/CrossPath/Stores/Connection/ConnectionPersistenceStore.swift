import Foundation

@MainActor
final class ConnectionPersistenceStore {
    enum StorageError: Error {
        case invalidState
        case unsupportedVersion
        case identityMismatch
    }

    private(set) var state: ConnectionStorageState
    private let fileURL: URL

    init(localProfileID: UUID, directory: URL? = nil) throws {
        let root = try directory ?? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("CrossPath/Connections", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        fileURL = root.appendingPathComponent(localProfileID.uuidString).appendingPathExtension("json")
        do {
            let data = try Data(contentsOf: fileURL)
            let loaded = try JSONDecoder().decode(ConnectionStorageState.self, from: data)
            guard loaded.version == ConnectionStorageState.currentVersion else { throw StorageError.unsupportedVersion }
            guard loaded.localProfileID == localProfileID else { throw StorageError.identityMismatch }
            guard loaded.isValid else { throw StorageError.invalidState }
            state = loaded
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            state = ConnectionStorageState(localProfileID: localProfileID)
        }
    }

    func transaction(_ update: (inout ConnectionStorageState) throws -> Void) throws {
        var candidate = state
        try update(&candidate)
        guard candidate.localProfileID == state.localProfileID else { throw StorageError.identityMismatch }
        guard candidate.isValid else { throw StorageError.invalidState }
        let data = try JSONEncoder().encode(candidate)
        #if os(iOS)
        try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
        #else
        try data.write(to: fileURL, options: .atomic)
        #endif
        state = candidate
    }

    func prune(at date: Date = .now) throws {
        try transaction { $0.prune(at: date) }
    }

    func clear() throws {
        try transaction { $0 = ConnectionStorageState(localProfileID: $0.localProfileID) }
    }
}
