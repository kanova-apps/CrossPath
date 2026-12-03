import Combine
import Foundation

@MainActor
final class BluetoothDiscoveryProvider: DiscoveryProviderProtocol {
    let source: DiscoverySource = .bluetooth
    private let service: any BluetoothDiscoveryProtocol
    init(service: any BluetoothDiscoveryProtocol) { self.service = service }
    var nearbyUsers: [NearbyUser] { service.nearbyUsers }
    var isDiscovering: Bool { service.isDiscovering }
    var nearbyUsersPublisher: AnyPublisher<[NearbyUser], Never> { service.nearbyUsersPublisher }
    var isDiscoveringPublisher: AnyPublisher<Bool, Never> { service.isDiscoveringPublisher }
    var errorMessagePublisher: AnyPublisher<String?, Never> { service.errorMessagePublisher }
    func startDiscovery(profile: UserProfile) { service.startDiscovery(profile: profile) }
    func stopDiscovery() { service.stopDiscovery() }
    func updateProfile(_ profile: UserProfile) { service.updateProfile(profile) }
}
