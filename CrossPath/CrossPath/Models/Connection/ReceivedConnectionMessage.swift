//
//  ReceivedConnectionMessage.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-02.
//

import Foundation

nonisolated struct ReceivedConnectionMessage:
    Equatable,
    Sendable {

    let message: ConnectionMessage

    let peerProfileID: UUID

    let receivedAt: Date

    init(
        message: ConnectionMessage,
        peerProfileID: UUID,
        receivedAt: Date = .now
    ) {

        self.message = message
        self.peerProfileID = peerProfileID
        self.receivedAt = receivedAt
    }

    var hasMatchingSender: Bool {

        message.senderID == peerProfileID
    }
}
