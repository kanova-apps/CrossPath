import Combine
import Foundation

@MainActor
final class DiscoveryCoordinator {
    private let providers: [any DiscoveryProviderProtocol]
    private var subscriptions = Set<AnyCancellable>()
    private var enabled = false
    private var failed = Set<DiscoverySource>()
    private var selected = Set<DiscoverySource>()
    @Published private(set) var nearbyUsers: [NearbyUser] = []
    @Published private(set) var isDiscovering = false
    private let errors = PassthroughSubject<String?, Never>()
    var nearbyUsersPublisher: AnyPublisher<[NearbyUser], Never> { $nearbyUsers.eraseToAnyPublisher() }
    var isDiscoveringPublisher: AnyPublisher<Bool, Never> { $isDiscovering.eraseToAnyPublisher() }
    var errorMessagePublisher: AnyPublisher<String?, Never> { errors.eraseToAnyPublisher() }

    init(providers: [any DiscoveryProviderProtocol]) {
        precondition(Set(providers.map(\.source)).count == providers.count)
        self.providers = providers
        for provider in providers {
            provider.nearbyUsersPublisher.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.refresh() }.store(in: &subscriptions)
            provider.isDiscoveringPublisher.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.refresh() }.store(in: &subscriptions)
            let source = provider.source
            provider.errorMessagePublisher.receive(on: DispatchQueue.main).sink { [weak self] message in
                guard let self, self.enabled, self.selected.contains(source), let message else { return }
                self.failed.insert(source)
                self.providers.first { $0.source == source }?.stopDiscovery()
                self.refresh()
                if self.failed.isSuperset(of: self.selected) { self.errors.send(message) }
            }.store(in: &subscriptions)
        }
    }
    func startDiscovery(profile: UserProfile, sources: Set<DiscoverySource>? = nil) {
        guard !enabled else { return }
        selected = sources ?? Set(providers.map(\.source))
        guard !selected.isEmpty else { return }
        enabled = true
        failed.removeAll()
        providers.filter { selected.contains($0.source) }.forEach { $0.startDiscovery(profile: profile) }
        refresh()
    }
    func stopDiscovery() {
        enabled = false
        providers.forEach { $0.stopDiscovery() }
        refresh()
    }
    func updateProfile(_ profile: UserProfile) {
        providers.forEach { $0.updateProfile(profile) }
        refresh()
    }
    private func refresh() {
        let active = enabled ? providers.filter { selected.contains($0.source) && !failed.contains($0.source) && $0.isDiscovering } : []
        let users = DiscoveryAggregator().merge(active.map(\.nearbyUsers))
        if nearbyUsers != users { nearbyUsers = users }
        if isDiscovering != !active.isEmpty { isDiscovering = !active.isEmpty }
    }
}
