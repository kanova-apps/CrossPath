//
//  PeerMessage.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated enum PeerMessageType: String, Codable, Sendable {
    case profile
    case connectionRequest
    case connectionAccepted
    case connectionDeclined
    case text
}

nonisolated struct PeerMessage: Codable, Identifiable, Sendable {

    var id: UUID = UUID()

    let type: PeerMessageType
    let senderID: UUID

    var recipientID: UUID?
    var profile: UserProfile?
    var text: String?

    var timestamp: Date = .now
}
