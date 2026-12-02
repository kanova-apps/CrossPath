A proximity-based iOS networking app for discovering meaningful connections through Bluetooth, shared interests, and intelligent matching. Built with SwiftUI and CoreBluetooth.

CrossPath MVP — Implementation Notes

 Deployment target:
 - iOS 17.0+
 - Swift 5 language mode
 - SwiftUI
 - CoreBluetooth
 - No third-party dependencies
 - No backend required

 Xcode:
 - Create an iOS App named CrossPath.
 - Select SwiftUI and Swift.
 - Add the source files above.
 - Add the Bluetooth usage description under Target > Info.
 - If Xcode generates Info.plist automatically, add the
   individual keys instead of replacing the generated file.

 Implemented:
 - Local profile creation and persistence
 - Opt-in Bluetooth advertising
 - Nearby Bluetooth device discovery
 - Local profile exchange
 - RSSI-based proximity classification
 - Rule-based compatibility scoring
 - Interest matching
 - Discovery filters
 - Radar visualization
 - Stale user removal

 Limitations:
 - Foreground discovery only.
 - Radar angles are illustrative, not actual directions.
 - RSSI does not provide reliable physical distance.
 - PeerMessage is a reserved model for future messaging.
 - Mutual connection requests and chat are not implemented.
 - Shared profiles are readable by nearby BLE clients.
 - Stable profile identifiers are used for this prototype.
 - Production requires authenticated profile exchange,
   rotating identifiers, consent controls, blocking,
   reporting and additional security measures.
 - Compatibility scoring is rule-based, not AI-based.

 Testing:
 - Install on two physical iPhones.
 - Create different profiles.
 - Enable Bluetooth on both devices.
 - Open CrossPath on both devices.
 - Start discovery on both devices.

 Verification:
 - Source has not been compiled in Xcode or tested
   on physical iPhones in this environment.
 - This is a functional-design MVP, not a verified
   production-ready social networking application.
 

