# CrossPath — Discover. Connect. Grow.

CrossPath is a privacy-first iOS networking application for discovering nearby people, finding shared interests and complementary goals, and building meaningful personal and professional connections.

Local networking works without mandatory account registration. Optional online services extend discovery and communication beyond local connectivity.

## Features

### Discovery

- Bluetooth proximity discovery and local profile exchange.
- Local Wi-Fi discovery using Bonjour and Apple's Network framework.
- Optional location-based discovery with configurable search radius and location permission.
- Radar and list views, discovery filters, timed sessions, event networking and stale-peer removal.
- User-controlled visibility and discovery preferences.

### Profiles and intelligent matching

- Personal profiles with professional information, interests, networking intentions and availability.
- Profile completion indicators and automatic profile saving.
- Shared-interest, rule-based, semantic and complementary-goal matching, with compatibility explanations.
- Networking opportunities based on what users are looking for and what they can offer.
- Matching caches and profile deduplication.

### Connections and communication

- Incoming and outgoing connection requests, acceptance and connection history.
- Encrypted nearby messaging over supported Bluetooth and local Wi-Fi connections.
- Optional online connections and messaging through Supabase.
- Voluntary contact sharing and digital QR networking cards.
- Crossed Paths encounter history and favourite profiles.

### Accounts, privacy and safety

- Optional email-based accounts, verification, sign-in and password recovery.
- Local profile storage and configurable profile sharing.
- Cryptographic device identity, secure sessions and trusted-peer management.
- Content filtering, user blocking and in-app safety reporting.
- Anonymous authentication for supported safety reporting without a registered account.
- Personal data management, local reset and account deletion flows.
- Onboarding and acceptance of Terms of Use and Community Guidelines.

## Technology stack

| Component | Technology |
| --- | --- |
| Platform | iOS 17.0+ |
| Language | Swift (Swift 5 language mode) |
| UI | SwiftUI |
| State management | SwiftUI, Combine, Swift concurrency |
| Local discovery | CoreBluetooth, Network, Bonjour |
| Location | CoreLocation, PostGIS |
| Cryptography | CryptoKit, Keychain-backed identity/session storage |
| Backend | Supabase Auth, PostgreSQL, Realtime, Edge Functions |
| Dependency management | Swift Package Manager |
| Supabase Swift SDK | 2.55.8 (resolved in this snapshot) |
| Testing | XCTest, Xcode command-line tools, GitHub Actions |

## Project structure

```text
CrossPath/                       # Repository root
├── README.md
├── scripts/validate-ios.sh
├── .github/workflows/ios-validation.yml
└── CrossPath/
    ├── CrossPath.xcodeproj/
    ├── CrossPath/
    │   ├── App/
    │   ├── Configuration/
    │   ├── Models/
    │   ├── ViewModels/
    │   ├── Views/
    │   ├── Services/
    │   ├── Stores/
    │   └── PrivacyInfo.xcprivacy
    ├── CrossPathTests/
    ├── CrossPathUITests/
    ├── supabase/
    │   ├── migrations/
    │   ├── functions/
    │   ├── production_fresh.sql
    │   └── verify.sql
    └── tests/rls.sql
```

## Architecture

| Component | Responsibility |
| --- | --- |
| `DiscoveryViewModel` | Discovery state, user preferences and presentation coordination |
| `BluetoothDiscoveryService` | Bluetooth advertising, scanning and peer communication |
| `LocalNetworkDiscoveryProvider` | Local Wi-Fi discovery and supported peer exchanges |
| `DiscoveryCoordinator` / `DiscoveryAggregator` | Discovery provider coordination and result aggregation |
| `IntelligentMatchingCoordinator` | Compatibility and intelligent matching orchestration |
| `ProfileStore` | Local profile persistence |
| `DiscoverySessionService` | Discovery session lifecycle and expiration |
| `AuthenticationService` | Optional cloud authentication |
| `CloudBackendService` | Cloud networking operations |
| `SafetyReportingService` | Backend-supported safety reporting |

## Build environments

| Configuration | Scheme | Backend | Compilation condition |
| --- | --- | --- | --- |
| Debug | CrossPath | Development | `DEBUG` |
| Beta | CrossPath-Beta | Development | `CROSSPATH_BETA` |
| Release | CrossPath | Production | `CROSSPATH_PRODUCTION_NETWORKING` |

The current project explicitly enables production cloud networking through `CROSSPATH_PRODUCTION_NETWORKING`. Experimental discovery remains restricted to Debug and Beta by `NetworkingBuildConfiguration`. Do not assume every experimental feature is enabled in Release.

## Getting started

1. Clone or extract the repository.
2. Open `CrossPath/CrossPath.xcodeproj` in a compatible version of Xcode.
3. Allow Swift Package Manager to resolve dependencies.
4. Select the `CrossPath` scheme and configure signing with your Apple Developer team. The configured app bundle identifier is `ca.kanova.CrossPath`.
5. Verify the target's Bluetooth, Local Network, Bonjour, location and camera permission descriptions and capabilities for the features being tested.
6. Configure the appropriate backend settings if testing online features.
7. Build and run on a physical iPhone. Accept the required policies, create a profile and start discovery.

## Backend configuration

Configure the following Xcode build settings for the intended environment:

| Build setting | Info.plist key / purpose |
| --- | --- |
| `CROSSPATH_SUPABASE_HOST` | `CrossPathSupabaseURL` (HTTPS host) |
| `CROSSPATH_SUPABASE_KEY` | `CrossPathSupabaseKey` (publishable key) |
| `CROSSPATH_SAFETY_KEY` | `CrossPathSafetyPublishableKey` (production reporting key) |

Use development credentials for Debug/Beta and production credentials for Release. `SupabaseConfiguration` validates the expected environment host and publishable-key format. Never embed a service-role key, SMTP password or administrative credential in the app.

The repository includes ten ordered cloud migrations (`202612030001`–`202612030010`), a fresh-production SQL script, verification SQL, RLS tests and account-deletion Edge Function sources. Review existing database state before applying migrations; do not blindly rerun initialization against an existing production database. Safety reporting also requires its deployed backend endpoint and appropriate database permissions.

Configure email authentication and callback handling for the selected environment. Verify email delivery, registration, recovery, account deletion, RLS, Realtime and expiration cleanup before distributing online features.

## Testing

From the Git repository root on macOS:

```bash
bash scripts/validate-ios.sh
```

The existing validation script runs Debug unit tests and a Release simulator build. Test results are written under `.ci-results/`. The repository also contains a GitHub Actions validation workflow and UI test target.

### Physical-device integration checklist

| Scenario | Verification |
| --- | --- |
| Bluetooth | Two devices in range; discover, request, accept and message |
| Wi-Fi | Same local network; Bluetooth off; discover, request, accept and message |
| Location | Two separate registered accounts; grant permission, select radius, discover |
| Online | Verify email, sign in, connect, message and recover account |
| Privacy | Denied permissions, visibility, session expiry, blocking and reporting |
| Persistence | Profile autosave, favourites, encounter history, restart and reset |
| Release | Production routing, enabled features, privacy manifest and signed archive |

Simulator validation does not replace physical-device or live-backend integration testing.

## Technical limitations

- Discovery depends on device capabilities, permissions, connectivity and operating-system restrictions. Foreground operation is the baseline; continuous background discovery is not guaranteed.
- Radar angles are illustrative, not actual bearings. Bluetooth RSSI is an approximate proximity indicator, not a reliable distance measurement.
- Local Wi-Fi communication depends on peer reachability and network configuration; some networks isolate clients.
- Location discovery is optional and depends on permission, internet access, valid cloud profiles and active location records.
- Compatibility scores are estimates, not guarantees of suitability or real-world identity.
- Nearby cryptographic protections do not imply end-to-end encryption of online messages or an independent security audit.
- Backend availability and production deployment must be verified separately from the source code.

## Release information

- App: CrossPath
- Platform: iOS
- Pricing: Free
- Source snapshot: December 6, 2026
- Configured marketing version: 1.0.0
- Configured build number: 1

The version and build number above reflect the supplied Xcode project, not necessarily the latest uploaded App Store Connect build. App Review status and public availability are not established by this repository snapshot.

## Privacy, community and support

- [Privacy Policy](https://kanova-apps.github.io/crosspath/privacy/)
- [Community Guidelines](https://kanova-apps.github.io/crosspath/community/)
- Support: [kanova.support@gmail.com](mailto:kanova.support@gmail.com)

---

Discover people. Create opportunities.

**CrossPath — Meaningful connections start nearby.**
