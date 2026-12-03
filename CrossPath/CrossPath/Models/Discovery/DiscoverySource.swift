import Foundation

nonisolated enum DiscoverySource: String, Codable, Sendable {
    case bluetooth, localNetwork, geographicLocation
}

nonisolated enum DiscoveryProximity: Equatable, Sendable {
    case bluetoothRSSI(Int)
    case sharedNetwork
    case geographicDistance(meters: Double)
    case unknown
}
