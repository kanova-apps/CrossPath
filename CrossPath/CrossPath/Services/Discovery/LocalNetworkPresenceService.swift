import Foundation
import Combine
import Network

/// Anonymous, foreground-only Bonjour presence probe. Never publishes profiles.
@MainActor
final class LocalNetworkPresenceService: ObservableObject {
    static let serviceType = "_crosspath._tcp"
    @Published private(set) var peerCount = 0
    @Published private(set) var isRunning = false
    @Published private(set) var status = "Stopped"
    private var listener: NWListener?
    private var browser: NWBrowser?
    private var generation = UUID()
    private var localName = ""
    private var listenerReady = false
    private var browserReady = false

    func start() {
        guard !isRunning else { return }
        let token = UUID()
        generation = token
        localName = UUID().uuidString
        do {
            let listener = try NWListener(using: .tcp)
            listener.service = NWListener.Service(name: localName, type: Self.serviceType)
            // Presence only: no inbound profile or data exchange.
            listener.newConnectionHandler = { connection in connection.cancel() }
            let browser = NWBrowser(for: .bonjour(type: Self.serviceType, domain: nil), using: .tcp)
            self.listener = listener
            self.browser = browser
            isRunning = true
            status = "Starting local discovery…"
            listener.stateUpdateHandler = { [weak self] state in
                Task { @MainActor [weak self] in
                    guard let self, self.generation == token else { return }
                    switch state {
                    case .ready: self.listenerReady = true; self.refreshStatus()
                    case .waiting(let error): self.listenerReady = false; self.status = "Listener waiting: \(error)"
                    case .failed(let error): self.fail("Listener failed: \(error)")
                    case .cancelled: self.stop()
                    default: break
                    }
                }
            }
            browser.stateUpdateHandler = { [weak self] state in
                Task { @MainActor [weak self] in
                    guard let self, self.generation == token else { return }
                    switch state {
                    case .ready: self.browserReady = true; self.refreshStatus()
                    case .waiting(let error): self.browserReady = false; self.peerCount = 0; self.status = "Browser waiting: \(error)"
                    case .failed(let error): self.fail("Browser failed: \(error)")
                    case .cancelled: self.stop()
                    default: break
                    }
                }
            }
            browser.browseResultsChangedHandler = { [weak self] results, _ in
                let names = Set(results.compactMap { result -> String? in
                    guard case let .service(name, _, _, _) = result.endpoint else { return nil }
                    return name
                })
                Task { @MainActor [weak self] in
                    guard let self, self.generation == token else { return }
                    self.peerCount = names.subtracting([self.localName]).count
                }
            }
            listener.start(queue: .main)
            browser.start(queue: .main)
        } catch { fail("Unable to start: \(error)") }
    }

    func stop() {
        generation = UUID()
        listener?.cancel(); browser?.cancel()
        listener = nil; browser = nil
        listenerReady = false; browserReady = false
        peerCount = 0; isRunning = false; status = "Stopped"
    }

    private func refreshStatus() {
        if listenerReady && browserReady { status = "Discovering local services" }
    }
    private func fail(_ message: String) { stop(); status = message }
}
