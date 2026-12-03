# CrossPath Phase 3A — Bonjour transport feasibility

Incremental developer-only patch for Phase 2. This intentionally does not add unverified Bonjour endpoints to DiscoveryCoordinator or disclose profiles. Existing secure Bluetooth handshake and pinned identity policies must be ported to a network transport before production profile discovery. No Bluetooth code is changed.

## Integration
Add the two Swift files to the app target. In the existing Info.plist (merge, do not replace), add NSLocalNetworkUsageDescription (String): "CrossPath uses your local network to discover nearby participating devices when you enable local discovery." Add NSBonjourServices (Array of Strings) with `_crosspath._tcp`. No multicast entitlement is needed for ordinary Bonjour browsing/advertising. Present LocalNetworkDiagnosticView() from a temporary DEBUG-only navigation destination. Do not expose it to production users or use it to bypass hidden-profile settings. The test publishes only a random per-session service name; no profile ID, name or personal data. It cancels incoming connections. It stops when leaving the screen or becoming inactive.

## Device tests
1. Two physical iPhones on same non-isolated Wi-Fi; open diagnostic, tap Start on each, allow Local Network permission. Expect one other service name each.
2. Stop on one device; other should eventually report zero (Bonjour cache delays possible).
3. Deny permission; inspect waiting/failure status; stop and retry after enabling permission in Settings.
4. Background either device; confirm its test stops. Return and manually restart.
5. Repeat on guest Wi-Fi with client isolation; zero peers may be expected.
6. Run existing Phase 2 regression suite. No changes to its source.

## Limitations / next gate
Names are unauthenticated, may be spoofed or renamed by Bonjour, and do not represent unique people. No physical distance is inferred. The diagnostic does not implement profile exchange, secure connections, coordinator integration, or Wi-Fi messaging. Phase 3B must implement authenticated encrypted transport using existing identity/trust policies, privacy gating, source-aware filtering and deduplication, and independent provider lifecycle. Xcode build and device tests are required; Linux syntax parsing is not type checking against Apple's SDK.
