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
    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }
    func start() {
        active = true
        message = ""
        location = nil
        manager.requestWhenInUseAuthorization()
        updateAuthorization()
    }
    func stop() { active = false; manager.stopUpdatingLocation(); location = nil }
    private func updateAuthorization() {
        guard active else { return }
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse: manager.startUpdatingLocation()
        case .denied, .restricted: message = "Location permission unavailable."
        default: break
        }
    }
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor [weak self] in self?.updateAuthorization() }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last, last.horizontalAccuracy >= 0,
              abs(last.timestamp.timeIntervalSinceNow) < 60 else { return }
        Task { @MainActor [weak self] in
            guard let self, self.active else { return }
            self.location = last
        }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let message = error.localizedDescription
        Task { @MainActor [weak self] in self?.message = message }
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
                    if let fix = location.location, fix.horizontalAccuracy >= 0, abs(fix.timestamp.timeIntervalSinceNow) < 60 {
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
