import Foundation

@MainActor
struct ConnectionRequestStore {
    let persistence: ConnectionPersistenceStore
    var requests: [ConnectionRequest] { persistence.state.requests }
    func request(id: UUID) -> ConnectionRequest? { requests.first { $0.id == id } }
    func requests(for remoteID: UUID) -> [ConnectionRequest] {
        requests.filter { $0.otherProfileID(for: persistence.state.localProfileID) == remoteID }
    }
    func upsert(_ request: ConnectionRequest) throws {
        try persistence.transaction { state in
            if let index = state.requests.firstIndex(where: { $0.id == request.id }) {
                state.requests[index] = request
            } else { state.requests.append(request) }
        }
    }
}
