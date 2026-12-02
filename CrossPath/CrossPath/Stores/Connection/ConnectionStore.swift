import Foundation

@MainActor
struct ConnectionStore {
    let persistence: ConnectionPersistenceStore
    var connections: [Connection] { persistence.state.connections }
    func connection(for remoteID: UUID) -> Connection? { connections.first { $0.remoteProfileID == remoteID } }
    func upsert(_ connection: Connection) throws {
        try persistence.transaction { state in
            if let index = state.connections.firstIndex(where: { $0.id == connection.id }) {
                state.connections[index] = connection
            } else { state.connections.append(connection) }
        }
    }
    func remove(remoteID: UUID) throws {
        try persistence.transaction { $0.connections.removeAll { $0.remoteProfileID == remoteID } }
    }
}
