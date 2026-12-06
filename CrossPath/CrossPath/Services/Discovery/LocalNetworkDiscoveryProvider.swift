import Foundation
import Combine
import Network

/// Foreground provider. Unknown-peer exchange requires explicit opt-in.
@MainActor
final class LocalNetworkDiscoveryProvider: DiscoveryProviderProtocol, ConnectionTransportProtocol {
    let source: DiscoverySource = .localNetwork
    @Published private(set) var nearbyUsers: [NearbyUser] = []
    @Published private(set) var isDiscovering = false
    private let errors = PassthroughSubject<String?, Never>()
    var nearbyUsersPublisher: AnyPublisher<[NearbyUser], Never> { $nearbyUsers.eraseToAnyPublisher() }
    var isDiscoveringPublisher: AnyPublisher<Bool, Never> { $isDiscovering.eraseToAnyPublisher() }
    var errorMessagePublisher: AnyPublisher<String?, Never> { errors.eraseToAnyPublisher() }
    private let allowFirstContact: Bool
    private var sessionKeys: [UUID: Data] = [:]
    private var pendingKeys: [UUID: Data] = [:]
    private var pendingPeers: [UUID: UUID] = [:]
    private let identity = DeviceIdentityService()
    private let allowed: @MainActor (UUID) -> Bool
    var chatAuthorized: (UUID, UUID) -> Bool = { _, _ in false }
    var onChat: (UUID, BluetoothChatMessage) -> Void = { _, _ in }
    private let connectionSubject = PassthroughSubject<ReceivedConnectionMessage, Never>()
    var receivedConnectionMessagePublisher: AnyPublisher<ReceivedConnectionMessage, Never> { connectionSubject.eraseToAnyPublisher() }
    private var connectionOutbox: [UUID: ConnectionMessage] = [:]
    func canSendConnectionMessage(to peer: UUID) -> Bool {
        guard isDiscovering, allowed(peer), let local = profile?.id,
              let key = sessionKeys[peer], let store = try? TrustedPeerStore(localProfileID: local),
              store.identity(for: peer)?.publicKey == key else { return false }
        if UserDefaults.standard.bool(forKey: "crosspath.privacy.verifiedOnly"), store.independentlyVerifiedKey(for: peer) != key { return false }
        return nearbyUsers.contains { $0.id == peer && Date().timeIntervalSince($0.lastSeen) <= 40 }
    }
    func sendConnectionMessage(_ message: ConnectionMessage) async throws {
        guard message.senderID == profile?.id, !message.isExpired(), canSendConnectionMessage(to: message.recipientID), connectionOutbox.count < 200 else { throw ConnectionTransportError.peerUnavailable }
        let payload = try ConnectionMessageCodec().encode(message)
        guard payload.count <= 511 else { throw ConnectionTransportError.invalidMessage }
        let token = generation
        connectionOutbox[message.id] = message
        defer { connectionOutbox.removeValue(forKey: message.id) }
        tick()
        for _ in 0..<350 {
            try Task.checkCancellation()
            guard generation == token, canSendConnectionMessage(to: message.recipientID) else { throw ConnectionTransportError.peerUnavailable }
            if connectionOutbox[message.id] == nil { return }
            try await Task.sleep(for: .milliseconds(100))
        }
        throw ConnectionTransportError.peerUnavailable
    }
    private var chatOutbox: [UUID: BluetoothChatMessage] = [:]
    func canSendChat(to peer: UUID, request: UUID) -> Bool {
        guard isDiscovering, allowed(peer), chatAuthorized(peer, request),
              let local = profile?.id, let key = sessionKeys[peer],
              (try? TrustedPeerStore(localProfileID: local))?.identity(for: peer)?.publicKey == key else { return false }
        return nearbyUsers.contains { $0.id == peer && Date().timeIntervalSince($0.lastSeen) <= 40 }
    }
    func sendChat(_ message: BluetoothChatMessage) throws {
        guard message.senderID == profile?.id, canSendChat(to: message.recipientID, request: message.requestID),
              chatOutbox[message.id] != nil || chatOutbox.count < 256 else { throw ConnectionTransportError.peerUnavailable }
        _ = try message.encode()
        chatOutbox[message.id] = message
    }
    private var profile: UserProfile?
    private var listener: NWListener?
    private var browser: NWBrowser?
    private var generation = UUID()
    private var name = ""
    private var endpoints = Set<NWEndpoint>()
    private var jobs: [UUID: (NWConnection, Task<Void, Never>)] = [:]
    private var refreshTask: Task<Void, Never>?

    init(allowFirstContact: Bool = false, allowed: @escaping @MainActor (UUID) -> Bool) {
        self.allowFirstContact = allowFirstContact
        self.allowed = allowed
    }

    func startDiscovery(profile: UserProfile) {
        guard !isDiscovering else { return }
        self.profile = profile
        let token = UUID(); generation = token
        name = UUID().uuidString
        do {
            let listener = try NWListener(using: .tcp)
            listener.service = .init(name: name, type: "_crosspath._tcp")
            let browser = NWBrowser(for: .bonjour(type: "_crosspath._tcp", domain: nil), using: .tcp)
            self.listener = listener; self.browser = browser
            listener.newConnectionHandler = { [weak self] connection in
                Task { @MainActor [weak self] in
                    guard let self, self.generation == token else { connection.cancel(); return }
                    self.launch(connection, initiator: false)
                }
            }
            listener.stateUpdateHandler = { [weak self] state in
                Task { @MainActor [weak self] in
                    guard let self, self.generation == token else { return }
                    if case .failed(let error) = state { self.fail(error) }
                }
            }
            browser.stateUpdateHandler = { [weak self] state in
                Task { @MainActor [weak self] in
                    guard let self, self.generation == token else { return }
                    if case .failed(let error) = state { self.fail(error) }
                }
            }
            browser.browseResultsChangedHandler = { [weak self] results, _ in
                Task { @MainActor [weak self] in
                    guard let self, self.generation == token else { return }
                    self.endpoints = Set(results.compactMap { result in
                        guard case .service(let name, _, _, _) = result.endpoint, name != self.name else { return nil }
                        return result.endpoint
                    })
                }
            }
            isDiscovering = true
            listener.start(queue: .main); browser.start(queue: .main)
            refreshTask = Task { @MainActor [weak self] in
                while !Task.isCancelled {
                    guard let self, self.generation == token else { return }
                    self.tick()
                    do { try await Task.sleep(for: .seconds(15)) } catch { return }
                }
            }
        } catch { fail(error) }
    }

    func stopDiscovery() {
        generation = UUID(); isDiscovering = false
        refreshTask?.cancel(); refreshTask = nil
        listener?.cancel(); browser?.cancel(); listener = nil; browser = nil
        for (_, job) in jobs { job.0.cancel(); job.1.cancel() }
        jobs.removeAll(); connectionOutbox.removeAll(); chatOutbox.removeAll(); sessionKeys.removeAll(); pendingKeys.removeAll(); pendingPeers.removeAll(); endpoints.removeAll(); nearbyUsers.removeAll(); profile = nil
    }

    func updateProfile(_ profile: UserProfile) {
        guard isDiscovering else { return }
        if self.profile?.id != profile.id { stopDiscovery(); return }
        self.profile = profile
        // Cancel in-flight exchanges so changed privacy fields are not sent later.
        for (_, job) in jobs { job.0.cancel(); job.1.cancel() }
        jobs.removeAll(); pendingKeys.removeAll(); pendingPeers.removeAll(); nearbyUsers.removeAll()
    }

    private func fail(_ error: Error) { stopDiscovery(); errors.send("Local network: \(error)") }
    private func tick() {
        nearbyUsers.removeAll { Date().timeIntervalSince($0.lastSeen) > 40 || !allowed($0.profile.id) || !eligible($0.profile.id) }
        for endpoint in endpoints.prefix(8) where jobs.count < 8 {
            launch(NWConnection(to: endpoint, using: .tcp), initiator: true)
        }
    }
    private func verifiedKey(_ peer: UUID) -> Data? {
        guard let id = profile?.id else { return nil }
        return (try? TrustedPeerStore(localProfileID: id))?.independentlyVerifiedKey(for: peer)
    }
    private func eligible(_ peer: UUID) -> Bool {
        if !allowFirstContact { return verifiedKey(peer) != nil }
        guard let key = sessionKeys[peer] else { return false }
        return accepts(peer, key: key)
    }
    private func accepts(_ peer: UUID, key: Data) -> Bool {
        guard let local = profile?.id, let store = try? TrustedPeerStore(localProfileID: local) else { return false }
        if !allowFirstContact { return store.independentlyVerifiedKey(for: peer) == key }
        if let pinned = store.identity(for: peer), pinned.publicKey != key { return false }
        if let seen = sessionKeys[peer], seen != key { return false }
        if let pending = pendingKeys[peer], pending != key { return false }
        return sessionKeys[peer] != nil || sessionKeys.count < 256
    }
    private func launch(_ connection: NWConnection, initiator: Bool) {
        guard isDiscovering, jobs.count < 8, let local = profile?.id else { connection.cancel(); return }
        let job = UUID(), token = generation
        let task = Task { @MainActor [weak self] in
            guard let self else { connection.cancel(); return }
            defer {
                connection.cancel(); self.jobs.removeValue(forKey: job)
                if let peer = self.pendingPeers.removeValue(forKey: job) { self.pendingKeys.removeValue(forKey: peer) }
            }
            let timeout = Task { @MainActor in
                do { try await Task.sleep(for: .seconds(35)) } catch { return }
                connection.cancel()
            }
            defer { timeout.cancel() }
            do {
                connection.start(queue: .main)
                // Fixed-length public bootstrap, not a proof of identity.
                let bytes = try self.identity.publicBootstrap(for: local)
                try await Self.send(bytes, on: connection)
                let remote = try PublicIdentityBootstrap.decode(await Self.receive(on: connection))
                guard self.generation == token, !Task.isCancelled, self.allowed(remote.profileID),
                      self.accepts(remote.profileID, key: remote.publicKey) else { return }
                let key = remote.publicKey
                guard self.pendingKeys[remote.profileID] == nil else { return }
                self.pendingKeys[remote.profileID] = key
                self.pendingPeers[job] = remote.profileID
                try remote.validate(localID: local, blocked: false, pinnedKey: key)
                let trust = try TrustedPeerStore(localProfileID: local)
                let exchange = LocalNetworkSecureProfileExchange(connection: connection, identity: self.identity, trust: trust)
                let result = try await exchange.exchange(localID: local, peerID: remote.profileID, initiator: initiator, connectionAlreadyStarted: true,
                    firstContactKey: self.allowFirstContact ? key : nil,
                    allowed: { [weak self] in
                        guard let self else { return false }
                        return self.generation == token && self.jobs[job] != nil && self.allowed(remote.profileID) && self.accepts(remote.profileID, key: key)
                    }, sharedProfile: { [weak self] in self?.profile }, chatExchange: { [weak self, weak exchange] session in
                        guard let self, let exchange else { return }
                        @MainActor
                        func trusted() -> Bool {
                            guard self.generation == token, self.jobs[job] != nil, self.allowed(remote.profileID),
                                  let store = try? TrustedPeerStore(localProfileID: local), store.identity(for: remote.profileID)?.publicKey == key else { return false }
                            return !UserDefaults.standard.bool(forKey: "crosspath.privacy.verifiedOnly") || store.independentlyVerifiedKey(for: remote.profileID) == key
                        }
                        // The signed handshake has completed and the encrypted profile ID matches.
                        // Pin on first use, just as the Bluetooth bootstrap does; not human identity verification.
                        if self.generation == token, self.jobs[job] != nil, self.allowed(remote.profileID),
                           self.accepts(remote.profileID, key: key),
                           !UserDefaults.standard.bool(forKey: "crosspath.privacy.verifiedOnly") {
                            _ = try TrustedPeerStore(localProfileID: local).pinVerifiedKey(key, for: remote.profileID)
                        }
                        let request = self.connectionOutbox.values.first { $0.recipientID == remote.profileID && trusted() && !$0.isExpired() }
                        let message = self.chatOutbox.values.first { $0.recipientID == remote.profileID && trusted() && self.chatAuthorized(remote.profileID, $0.requestID) }
                        let payload: Data
                        if let request { payload = Data([0x52]) + (try ConnectionMessageCodec().encode(request)) }
                        else { payload = Data([0x43]) + (try message.map { try $0.encode() } ?? Data()) }
                        try await exchange.send(session.seal(payload))
                        let packet = try session.open(await exchange.receive())
                        guard trusted() else { return }
                        if let request { self.connectionOutbox.removeValue(forKey: request.id) }
                        else if let message { self.chatOutbox.removeValue(forKey: message.id) }
                        guard packet.count > 1 else { return }
                        if packet.first == 0x52 {
                            let incoming = try ConnectionMessageCodec().decode(Data(packet.dropFirst()))
                            guard incoming.senderID == remote.profileID, incoming.recipientID == local, !incoming.isExpired() else { return }
                            self.connectionSubject.send(ReceivedConnectionMessage(message: incoming, peerProfileID: remote.profileID))
                        } else if packet.first == 0x43 {
                            let incoming = try BluetoothChatMessage.decode(Data(packet.dropFirst()))
                            guard incoming.senderID == remote.profileID, incoming.recipientID == local,
                                  self.chatAuthorized(remote.profileID, incoming.requestID) else { return }
                            self.onChat(remote.profileID, incoming)
                        }
                    })
                guard self.generation == token, self.jobs[job] != nil, !Task.isCancelled, self.allowed(result.id), self.accepts(result.id, key: key) else { return }
                if self.allowFirstContact { self.sessionKeys[result.id] = key }
                let user = NearbyUser(id: result.id, profile: result, rssi: -127, discoverySource: .localNetwork, alternateProximity: .sharedNetwork)
                self.nearbyUsers.removeAll { $0.profile.id == result.id }
                self.nearbyUsers.append(user)
            } catch { /* Individual peer failures must not stop discovery. */ }
        }
        jobs[job] = (connection, task)
    }
    private static func send(_ data: Data, on connection: NWConnection) async throws {
        try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
            connection.send(content: data, completion: .contentProcessed { error in
                if let error { c.resume(throwing: error) } else { c.resume() }
            })
        }
    }
    private static func receive(on connection: NWConnection) async throws -> Data {
        try await withCheckedThrowingContinuation { c in
            connection.receive(minimumIncompleteLength: 49, maximumLength: 49) { data, _, _, error in
                if let error { c.resume(throwing: error) }
                else if let data, data.count == 49 { c.resume(returning: data) }
                else { c.resume(throwing: LocalNetworkSecureProfileExchange.Failure.invalidFrame) }
            }
        }
    }
}
