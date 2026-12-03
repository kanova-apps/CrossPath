# CrossPath: Discover & Connect

CrossPath is a privacy-first, proximity-based iOS networking application designed to help people discover meaningful personal and professional connections through Bluetooth, shared interests, and intelligent matching.

Built natively with SwiftUI, CoreBluetooth, and CryptoKit, CrossPath enables nearby networking without GPS tracking, mandatory account registration, or a backend server.

## Release Status

-   Version: 1.0.0 (Build 1)
-   Platform: iOS
-   Submitted to Apple App Review: December 3, 2026
-   Status at submission: Waiting for Review
-   Pricing: Free

## Features

### Nearby Discovery

-   Opt-in Bluetooth advertising and discovery
-   Local profile exchange
-   RSSI-based proximity classification
-   Radar and list visualization
-   Configurable discovery duration and automatic session expiration
-   Discovery filters and stale peer removal
-   Event networking

### Profiles and Matching

-   Local profile creation, editing, and persistence
-   Interests, professional information, connection intentions, and availability
-   Profile strength indicators
-   Rule-based compatibility scoring and shared-interest matching

### Connections

-   Crossed Paths history
-   Favourite profiles
-   Incoming and outgoing connection requests
-   Connection acknowledgments and request expiration
-   Encrypted nearby messaging and contact sharing

### Privacy and Safety

-   No mandatory account registration or login
-   No GPS location tracking
-   User-controlled discovery and profile visibility
-   Configurable privacy settings
-   Local content filtering and user blocking
-   Reporting through developer support email
-   Identity verification features
-   Personal data export and deletion
-   Terms of Use, Privacy Policy, and Community Guidelines acknowledgment

## Technology Stack

  Component                  Technology
  -------------------------- -------------------------------
  Language                   Swift (Swift 5 language mode)
  UI                         SwiftUI
  Nearby communication       CoreBluetooth
  Cryptography               CryptoKit
  State management           Combine and SwiftUI
  Persistence                On-device storage
  Backend                    Not required
  Third-party dependencies   None
  Deployment target          iOS 17.0+

## Architecture

CrossPath separates presentation, application state, discovery, matching, and persistence responsibilities.

-   `DiscoveryViewModel` --- coordinates discovery state and presentation.
-   `BluetoothDiscoveryService` --- manages Bluetooth advertising, scanning, and peer communication.
-   `ProfileStore` --- manages local profile persistence.
-   `MatchingService` --- evaluates profile compatibility.
-   `DiscoverySessionService` --- manages discovery sessions and expiration.

## Getting Started

1.  Open the CrossPath project in Xcode.
2.  Select the CrossPath scheme and configure signing with your Apple Developer team.
3.  Verify the Bluetooth usage description (`NSBluetoothAlwaysUsageDescription`) in the target's Info settings.
4.  Build and run on a compatible physical iPhone.
5.  Accept the required policies, complete or skip onboarding, and grant Bluetooth access.
6.  Create a valid profile and start discovery.

## Testing

Full nearby functionality requires two compatible physical devices running CrossPath within Bluetooth range.

1.  Install the app on both devices.
2.  Create different profiles with shared interests.
3.  Enable Bluetooth and grant permissions on both devices.
4.  Start discovery on both devices.
5.  Verify nearby profiles, compatibility scores, and proximity updates.
6.  Test connection requests, acknowledgments, messaging, contact sharing, favourites, and encounter history.
7.  Verify blocking, privacy settings, session expiration, and data deletion.

The simulator can be used for UI testing but does not replace physical-device Bluetooth testing.

## Technical Limitations

-   Bluetooth discovery and communication depend on device compatibility, permissions, range, and operating-system restrictions.
-   Reliable continuous background discovery is not guaranteed; foreground operation is the baseline.
-   Radar angles are illustrative and do not represent actual directions.
-   RSSI provides approximate proximity, not reliable physical distance.
-   Nearby messaging and contact exchange require compatible devices within Bluetooth range; there is no backend-based remote delivery.
-   Compatibility scoring is rule-based and is not a trained machine-learning model.
-   Cryptographic protection and identity verification should not be interpreted as an independent security audit or proof of real-world identity.

## Privacy and Community

-   [Privacy Policy](https://kanova-apps.github.io/crosspath/privacy/)
-   [Community Guidelines](https://kanova-apps.github.io/crosspath/community/)
-   Support: <kanova.support@gmail.com>

## Verification and Release Notes

Version 1.0.0 has been built and submitted to App Review. Apple approval and public availability are pending as of the submission date. This README reflects the reported implementation; it does not constitute independent source-code verification, physical-device testing, or a security audit.
