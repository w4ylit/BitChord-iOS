# iOS 15 port: compatibility audit and implementation status

This branch is the working branch for the iOS 15 port. The upstream `main` branch is left unchanged.

## Scope

- iPhone and iPad deployment target: iOS 15.
- Keep the existing native SwiftUI product, YouTube Music sign-in/search/browse/playback, queue, library, lyrics, downloads, and the artwork-driven player.
- Keep the Android repository as the behavioral reference; do not replace the app with a WebView or a reduced demo player.
- Preserve features where iOS 15 has an equivalent. Where an OS capability genuinely does not exist on iOS 15, document the limitation and keep the rest of the app working.

## Initial repository findings

The current iOS implementation is a substantial native app, not a blank shell. It already contains the YouTube Music InnerTube client and stream resolver, AVPlayer playback engine, queue and autoplay, lyrics providers, offline downloads, SMB/WebDAV libraries, Automix, artwork theming, widgets, share extension, and social integrations.

It is explicitly an iOS 17+ project today:

- `BitChordKit/Package.swift` declares `.iOS(.v17)`.
- `App/BitChord.xcodeproj/project.pbxproj` has two `IPHONEOS_DEPLOYMENT_TARGET = 17.0` settings.
- The package pins AMSMB2 4.0.3 and ONNX Runtime Swift package manager 1.24.2. Their iOS 15 compatibility must be verified rather than assumed.

## Confirmed source-level migration blockers

The current app uses APIs and language/runtime facilities newer than iOS 15. Examples confirmed in the checked-in source include:

- SwiftUI `NavigationStack` (iOS 16); navigation needs an iOS 15 implementation, not just a lower deployment setting.
- SwiftUI sheet detents and presentation background modifiers (iOS 16/17); sheets need compatible presentation behavior.
- SwiftUI `onChange` overloads with old/new values and the `initial:` argument (iOS 17); replace with iOS 15-compatible observation while preserving initial synchronization.
- Swift concurrency conveniences such as `Task.sleep(for:)` (newer OS availability); use duration-based nanosecond sleep or a guarded helper.
- SwiftUI `safeAreaPadding` (iOS 17); use compatible safe-area layout.
- Observation-framework environment injection and `@Observable` models are a major architectural boundary: the Observation framework is not available on iOS 15. The app needs a deliberate Combine/ObservableObject-compatible state strategy (or a split implementation), not isolated availability annotations.
- Widgets, App Intents, share integration, and system surfaces need their own availability audit. Some newer system integrations may need to be conditionally excluded on iOS 15 while in-app playback remains functional.

These are examples, not an exhaustive audit. Every app target, package target, dependency, and transitive API needs to be checked.

## Porting order

1. Establish an iOS 15-capable app architecture: state observation, navigation, presentation, safe-area handling, and concurrency helpers.
2. Check package dependencies and native C/C++/ONNX/SMB targets for iOS 15 deployment support and compatible binary slices.
3. Migrate the shared app shell and core playback path first: launch, Home/Search, stream resolution, AVPlayer, queue, background audio, lock-screen metadata and remote commands.
4. Migrate the full player, artwork theming, lyrics, library, downloads and settings.
5. Gate or replace widgets, App Intents, CarPlay and extension functionality according to the iOS 15 SDK's actual availability.
6. Build and run the package tests, app tests, and an iOS 15 simulator/device smoke test. Do not mark the port complete without a successful build and playback test on iOS 15.

## Validation status

- Repository access and write permission: confirmed for the fork.
- Working branch: `ios-15-port`.
- Source inspection: initial audit only.
- Xcode build, simulator run, device playback, and automated tests: not run in this environment. A GitHub source edit is not evidence that an iOS 15 binary builds.
- No deployment-target downgrade is made in this audit commit; doing so before the API and dependency migration would create a project that advertises iOS 15 while still failing to run or compile correctly.
