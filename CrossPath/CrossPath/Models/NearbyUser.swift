//
//  NearbyUser.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct NearbyUser: Identifiable, Equatable, Sendable {

    let id: UUID

    var profile: UserProfile

    var rssi: Int

    var lastSeen: Date = .now

    var matchScore: Int = 0

    var discoverySource: DiscoverySource = .bluetooth

    // Non-Bluetooth measurements are separate from the legacy RSSI field.
    var alternateProximity: DiscoveryProximity? = nil

    var discoveryProximity: DiscoveryProximity {
        alternateProximity ?? (discoverySource == .bluetooth ? .bluetoothRSSI(rssi) : .unknown)
    }

    var proximityTitle: String {
        if discoverySource == .localNetwork { return "Same Wi-Fi" }
        return proximity.title
    }

    // MARK: - Proximity

    var proximity: Proximity {
        switch rssi {
        case -55...0:
            return .immediate

        case -70 ..< -55:
            return .near

        default:
            return .far
        }
    }

    // MARK: - Proximity Type

    enum Proximity: String, Codable, CaseIterable, Sendable {

        case immediate
        case near
        case far

        var title: String {
            switch self {
            case .immediate: "Very close"
            case .near: "Nearby"
            case .far: "Within range"
            }
        }
    }
}
