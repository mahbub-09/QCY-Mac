# Working on QCY-Mac

QCY-Mac is a Swift 5.9+ macOS 13+ project with a SwiftUI menu-bar app, a shared CoreBluetooth/RCSP library, a diagnostic CLI and offline XCTest coverage.

## Structure

- `App/` and `QCY-Mac.xcodeproj/` contain the native application target.
- `Sources/RCSP/` contains framing and verified noise-configuration models.
- `Sources/QCYKit/` contains the shared Bluetooth transport and session state.
- `Sources/QCYDiscovery/` contains the diagnostic CLI.
- `Tests/` contains offline protocol and session tests.
- `docs/` contains architecture, protocol, hardware and experiment evidence.
- `scripts/` contains offline capture-analysis helpers and the optional local icon helper.

## Build and test

Run `swift test` for the complete offline suite and `swift build --product qcy-discovery` for the CLI. Build the Release app with the Xcode project and `-arch arm64` when validating the native target. Keep build products and DerivedData outside commits.

## Bluetooth and protocol safety

Use the shared transport and codec. Send only commands documented as verified for the supported N20 Pro configuration. Keep one control session active at a time, require explicit hardware approval before live tests, and treat acknowledgements plus independent state notifications as separate evidence. Do not transmit speculative settings, perform firmware operations or alter unrelated Bluetooth state.

## Tests and documentation

Add regression tests for behavior changes. Preserve unknown or unsupported device state rather than guessing. Distinguish mock-test results, packet evidence and owner-reported hardware observations. Update the relevant documentation with compatibility limits and uncertainty notes.

## Privacy

Never commit captures, Android reports, device addresses, peripheral identifiers, credentials, private screenshots, local paths, signing material, application bundles or restricted artwork. Use sanitized fixtures and relative paths in examples. Review staged filenames, contents and permissions before sharing.
