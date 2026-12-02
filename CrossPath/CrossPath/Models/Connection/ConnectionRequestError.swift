import Foundation

nonisolated enum ConnectionRequestError: LocalizedError, Equatable, Sendable {
    case invalidProfile
    case selfConnection
    case alreadyConnected
    case requestAlreadyExists
    case requestNotFound
    case invalidRequestState
    case requestExpired
    case profileBlocked
    case cooldownActive
    case outgoingLimitReached
    case incomingLimitReached
    case deliveryQueueFull
    case peerUnavailable
    case invalidMessage
    case identityMismatch
    case persistenceFailed
    case serviceInactive

    var errorDescription: String? {
        switch self {
        case .invalidProfile: "The selected profile is invalid."
        case .selfConnection: "You cannot connect with yourself."
        case .alreadyConnected: "You are already connected with this person."
        case .requestAlreadyExists: "A connection request already exists."
        case .requestNotFound: "The connection request was not found."
        case .invalidRequestState: "This action is not available for the current request."
        case .requestExpired: "The connection request has expired."
        case .profileBlocked: "This profile is blocked."
        case .cooldownActive: "Please wait before sending another request."
        case .outgoingLimitReached: "You have reached the outgoing request limit."
        case .incomingLimitReached: "The incoming request limit has been reached."
        case .deliveryQueueFull: "The connection delivery queue is full."
        case .peerUnavailable: "This person is no longer reachable."
        case .invalidMessage: "The connection message is invalid."
        case .identityMismatch: "The connection message identity does not match."
        case .persistenceFailed: "Unable to save the connection request."
        case .serviceInactive: "The connection request service is inactive."
        }
    }
}
