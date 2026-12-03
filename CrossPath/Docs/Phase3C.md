# CrossPath Phase 3C — verified-peer Wi-Fi provider (integration preview)

Prerequisites: Phase 2 and Phase 3B, iOS 17+, existing Bonjour Info.plist entries. Add LocalNetworkDiscoveryProvider.swift; replace LocalNetworkSecureProfileExchange.swift with the included backward-compatible version. Phase 3A diagnostic is separate: stop it before starting this provider. Do not enable both listeners concurrently.

## Integration (debug-only until Phase 3D)

Construct the provider and coordinator on the main actor using the existing Bluetooth service and live privacy policy:

```swift
let wifi = LocalNetworkDiscoveryProvider(allowed: { peerID in
    // Replace with live visibility, foreground, reset and blocking checks.
    // Fail closed until wired to the actual policy.
    false
})
let coordinator = DiscoveryCoordinator(providers: [
    BluetoothDiscoveryProvider(service: bluetoothService), wifi
])
// Retain coordinator for the session. Supply a freshly privacy-filtered profile.
coordinator.startDiscovery(profile: filteredProfile)
// Observe coordinator.nearbyUsersPublisher; stop on background or hidden state.
coordinator.stopDiscovery()
```

The sample intentionally denies all exchanges until the caller supplies a real policy. For isolated two-device testing, allow only the specific independently verified peer while the app is foregrounded and discovery is explicitly enabled. Use existing Trusted Identities workflow to verify both fingerprints independently before testing. Do not automatically confirm a fingerprint obtained over Wi-Fi. Use updateProfile on sharing changes and stop on reset, background, visibility changes or session expiration. The provider reloads trust before sharing and accepting profiles. The caller must enforce lifecycle and policy; no production ViewModel changes are included.

## Protocol and limits
- Random Bonjour service name per session. TCP peers exchange 49-byte public bootstrap records before the existing signed handshake and encrypted profile exchange. Bootstrap exposes stable profile UUID and public signing key to anyone who connects; this is linkable metadata, not anonymous discovery. Explicit opt-in only. A future privacy-preserving rendezvous protocol should replace this before broad rollout.
- Only independently verified peers can exchange profiles. Unknown peers are rejected; first-contact onboarding is NOT implemented. Existing trust semantics are preserved rather than silently upgrading unverified keys.
- Bounded eight concurrent connections, 35-second bootstrap/exchange deadline plus existing handshake timeout, 15-second refresh, 40-second stale expiry. Discovery is best effort; busy peers may be retried, and browse removal is not instantaneous. Waiting states and fairness under dense networks need further work.
- Wi-Fi observations use sharedNetwork with legacy RSSI sentinel -127. Do not present this as a measured distance. Existing aggregator prefers Bluetooth for duplicate IDs. Existing UI and transport assume Bluetooth; do not expose Wi-Fi-only rows in production until Phase 3D handles filters, radar and routing.
- Existing secure exchange is profile-only; Wi-Fi chat and requests are not implemented.

## Manual acceptance tests (not executed here)
1. Build in Xcode and run existing tests. On two physical devices grant local network permission, independently verify each other's fingerprints, and enable the debug integration with live policy.
2. Confirm verified peers exchange profiles on the same LAN with Bluetooth disabled (test provider directly; existing ViewModel still gates on Bluetooth).
3. Confirm unknown peers, mismatched keys, revoked trust, blocked IDs and self IDs never produce profile results. Verify no profile is sent if policy denies it. Public bootstrap metadata remains visible as noted above.
4. Run both providers with the coordinator; verify a duplicate profile appears once, Bluetooth transport identifier is retained, and Wi-Fi-only observations are marked sharedNetwork.
5. Stop during an exchange, change sharing policy, revoke trust, background, and restart. Confirm no stale results are published and sockets close. Confirm expired observations disappear and Bluetooth continues after a Wi-Fi failure.
6. Test denied local-network permission, isolated guest Wi-Fi, malformed/truncated frames, and connection floods. Inspect battery and network usage.

Validation: Swift frontend syntax parse only; no Apple SDK type checking, Xcode build, runtime or security audit. This is an incremental integration preview, not production-ready or full Phase 3C completion.
