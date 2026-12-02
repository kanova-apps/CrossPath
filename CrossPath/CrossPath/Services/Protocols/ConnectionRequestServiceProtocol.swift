import Foundation
import Combine

@MainActor
protocol ConnectionRequestServiceProtocol: AnyObject {
    var managementSnapshot: ConnectionManagementSnapshot { get }
    var managementSnapshotPublisher: AnyPublisher<ConnectionManagementSnapshot, Never> { get }
    func refreshManagementSnapshot()
    var requests: [ConnectionRequest] { get }
    var connections: [Connection] { get }
    var incomingRequests: [ConnectionRequest] { get }
    var outgoingRequests: [ConnectionRequest] { get }
    var pendingDeliveryCount: Int { get }
    var errorMessage: String? { get }
    var requestsPublisher: AnyPublisher<[ConnectionRequest], Never> { get }
    var connectionsPublisher: AnyPublisher<[Connection], Never> { get }
    func relationship(with profileID: UUID) -> ConnectionRelationship
    @discardableResult
    func sendRequest(to profile: UserProfile) throws -> ConnectionRequest
    func retryRequest(_ requestID: UUID) throws
    func acceptRequest(_ requestID: UUID) throws
    func declineRequest(_ requestID: UUID) throws
    func cancelRequest(_ requestID: UUID) throws
    func retryDecisionDelivery(_ requestID: UUID) throws
    func start()
    func stop()
}
