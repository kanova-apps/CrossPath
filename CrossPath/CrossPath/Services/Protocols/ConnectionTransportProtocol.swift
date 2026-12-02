//
//  ConnectionTransportProtocol.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-02.
//

import Foundation
import Combine

@MainActor
protocol ConnectionTransportProtocol: AnyObject {

    var receivedConnectionMessagePublisher:
        AnyPublisher<ReceivedConnectionMessage, Never> { get }

    func canSendConnectionMessage(
        to profileID: UUID
    ) -> Bool

    func sendConnectionMessage(
        _ message: ConnectionMessage
    ) async throws
}
