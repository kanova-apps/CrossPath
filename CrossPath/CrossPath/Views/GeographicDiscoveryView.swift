import SwiftUI
import CoreLocation
import Combine
import Supabase

@MainActor
final class GeographicLocation: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published var location: CLLocation?
    @Published var message = ""
    private var active = false
    private var lastRetry = Date.distantPast
    @Published private(set) var authorizationUnavailable = false
    var authorized: Bool {
        manager.authorizationStatus == .authorizedAlways || manager.authorizationStatus == .authorizedWhenInUse
    }
    static func validFix(_ fix: CLLocation, now: Date = Date()) -> Bool {
        CLLocationCoordinate2DIsValid(fix.coordinate) && fix.horizontalAccuracy.isFinite &&
        fix.horizontalAccuracy >= 0 && now.timeIntervalSince(fix.timestamp) >= -5 &&
        now.timeIntervalSince(fix.timestamp) < 60
    }
    var usableFix: CLLocation? {
        guard active, authorized, let location, Self.validFix(location) else { return nil }
        return location
    }
    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        manager.pausesLocationUpdatesAutomatically = false
        manager.distanceFilter = kCLDistanceFilterNone
    }
    func start() {
        active = true
        lastRetry = .distantPast
        message = ""
        location = nil
        authorizationUnavailable = false
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        updateAuthorization()
    }
    func retryFix() {
        guard active, authorized, Date().timeIntervalSince(lastRetry) >= 30 else { return }
        lastRetry = Date()
        manager.stopUpdatingLocation()
        manager.startUpdatingLocation()
    }
    func stop() { active = false; message = ""; manager.stopUpdatingLocation(); location = nil }
    private func updateAuthorization() {
        guard active else { return }
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse: authorizationUnavailable = false; manager.startUpdatingLocation()
        case .denied, .restricted:
            manager.stopUpdatingLocation(); location = nil; authorizationUnavailable = true
            message = "Location permission unavailable. Enable it in Settings to try again."
        default: break
        }
    }
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor [weak self] in self?.updateAuthorization() }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        Task { @MainActor [weak self] in
            guard let self, self.active, self.authorized, Self.validFix(last) else { return }
            self.location = last
            self.message = ""
        }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let message = error.localizedDescription
        Task { @MainActor [weak self] in guard let self, self.active else { return }; if self.usableFix == nil { self.location = nil }; self.message = message }
    }
}

struct GeographicDiscoveryView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var location = GeographicLocation()
    @State private var enabled = false
    @State private var radius = 5
    @State private var results: [CloudProfile] = []
    @State private var message = ""
    @State private var stopping = false
    private struct Coordinates: Encodable { let p_lat: Double; let p_lon: Double }
    private struct Radius: Encodable { let p_radius: Int }
    var body: some View {
        Form {
            Section("Geographic discovery") {
                Toggle("Share approximate location", isOn: $enabled).disabled(stopping)
                Picker("Radius", selection: $radius) {
                    ForEach([1,5,10,15,25], id: \.self) { Text("\($0) km").tag($0) }
                }
                Text("Your rounded location is sent to CrossPath while this screen is active. Other users receive profile information, not coordinates.")
                    .font(.caption)
                if !message.isEmpty { Text(message).font(.caption) }
                if !location.message.isEmpty { Text(location.message).font(.caption) }
            }
            Section("Nearby profiles") {
                ForEach(results, id: \.user_id) { profile in
                    VStack(alignment: .leading) {
                        Text(profile.display_name).font(.headline)
                        Text(profile.profession).font(.subheadline)
                        Text(profile.bio).font(.caption)
                        NavigationLink("View profile & connect") { CloudConnectionsView(peer: profile) }
                    }
                }
            }
        }
        .navigationTitle("Geographic Discovery")
        .task(id: enabled) {
            guard enabled else { return }
            guard let client = SupabaseClientProvider.shared.client else { message = "Cloud configuration unavailable."; enabled = false; return }
            do {
                let account = try await client.auth.session.user.id
                location.start()
                while !Task.isCancelled && enabled {
                    if location.authorizationUnavailable { enabled = false; break }
                    if let fix = location.usableFix {
                        guard try await client.auth.session.user.id == account else { enabled = false; break }
                        try Task.checkCancellation()
                        try await client.rpc("crosspath_geo_publish", params: Coordinates(p_lat: (fix.coordinate.latitude*100).rounded()/100, p_lon: (fix.coordinate.longitude*100).rounded()/100)).execute()
                        try Task.checkCancellation()
                        let rows: [CloudProfile] = try await client.rpc("crosspath_geo_search", params: Radius(p_radius: radius)).execute().value
                        try Task.checkCancellation()
                        results = rows
                        message = "Discovery active"
                    } else { results = []; message = "Waiting for a recent location fix" }
                    try await Task.sleep(for: .seconds(15))
                }
            } catch is CancellationError {} catch { message = error.localizedDescription; enabled = false }
        }
        .onChange(of: enabled) { _, value in if !value { stop() } }
        .onChange(of: scenePhase) { _, phase in if phase != .active { enabled = false; stop() } }
        .onDisappear { enabled = false; stop() }
    }
    private func stop() {
        location.stop(); results = []
        guard !stopping, let client = SupabaseClientProvider.shared.client else { return }
        stopping = true
        Task { @MainActor in
            defer { stopping = false }
            do { try await client.rpc("crosspath_geo_stop").execute() }
            catch { message = "Stop request failed; discovery expires automatically." }
        }
    }
}
