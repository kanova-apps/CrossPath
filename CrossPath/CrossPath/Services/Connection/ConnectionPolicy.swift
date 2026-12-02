//
//  ConnectionPolicy.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-02.
//

import Foundation

nonisolated enum ConnectionPolicy {

    static let requestExpiration: TimeInterval = 86_400

    static let declinedRequestCooldown: TimeInterval = 86_400

    static let deliveryTimeout: TimeInterval = 15

    static let retryInterval: TimeInterval = 5

    static let maximumDeliveryRetries = 3

    static let maximumPendingOutgoingRequests = 20

    static let maximumPendingIncomingRequests = 50

    static let maximumStoredConnections = 1_000

    static let maximumStoredRequests = 2_000

    static let maximumQueuedMessages = 200

    static let maximumProcessedMessages = 5_000

    static let requestRetentionInterval: TimeInterval =
        30 * 86_400

    static let processedMessageRetentionInterval: TimeInterval =
        7 * 86_400

    static let maximumMessageSize = 512
}
