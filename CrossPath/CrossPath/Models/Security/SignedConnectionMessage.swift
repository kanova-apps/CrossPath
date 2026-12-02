import Foundation

nonisolated struct SignedConnectionMessage: Equatable, Sendable {
    let payload: Data
    let publicKey: Data
    let signature: Data
}

nonisolated enum ConnectionSignatureError: Error, Equatable, Sendable {
    case malformedEnvelope, invalidSignature, identityMismatch, untrustedPeer, oversizedPayload
}
