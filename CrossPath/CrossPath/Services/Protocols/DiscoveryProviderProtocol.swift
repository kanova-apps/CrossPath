import Combine
import Foundation

@MainActor
protocol DiscoveryProviderProtocol: AnyObject {
    var source: DiscoverySource { get }
    var nearbyUsers: [NearbyUser] { get }
    var isDiscovering: Bool { get }
    var nearbyUsersPublisher: AnyPublisher<[NearbyUser], Never> { get }
    var isDiscoveringPublisher: AnyPublisher<Bool, Never> { get }
    var errorMessagePublisher: AnyPublisher<String?, Never> { get }
    func startDiscovery(profile: UserProfile)
    func stopDiscovery()
    func updateProfile(_ profile: UserProfile)
}
