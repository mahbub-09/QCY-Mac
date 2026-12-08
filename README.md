# QCY-Mac

QCY-Mac v0.1.0 is an unofficial native macOS menu bar companion for the **QCY MeloBuds N20 Pro, firmware V2.2.11**. It brings battery reads and noise control to the Mac while the earbuds serve as normal Bluetooth audio output. This is an independent project with no affiliation with or endorsement by QCY.

The diagnostic CLI successfully switched modes nine times on one physical pair. The listener confirmed the audible effect each time and uninterrupted music through the three playback transitions. The menu bar app builds and passes offline tests. Its hardware acceptance checklist is still open.

## Features

- A headphones menu with explicit device selection, BLE connection status, reconnection and launch-at-login preferences.
- Three raw hexadecimal battery bytes in wire order, refreshed about every 30 seconds while connected. Side ordering and the third field remain unknown.
- Normal, ANC and Transparency controls. The menu keeps a change pending until the earbuds acknowledge the command and report the requested state.
- A debugging CLI with discovery, battery and noise-control workflows.

## Build and install

Use a Mac with Xcode and its command-line tools. Development used Apple silicon, Xcode 27.2 and Swift 6.4.2. The application targets macOS 13 or later. From the root of a checkout with the local Swift package:

```sh
swift build
swift test
xcodebuild -project QCY-Mac.xcodeproj -scheme QCY-Mac -configuration Release -destination 'platform=macOS' -derivedDataPath build build
mkdir -p "$HOME/Applications"
ditto "build/Build/Products/Release/QCY-Mac.app" "$HOME/Applications/QCY-Mac.app"
open "$HOME/Applications/QCY-Mac.app"
```

Quit a running copy before updating. Click the headphones icon, choose **Connect** and grant Bluetooth access if prompted. Select your pair and wait for the mode and battery fields. **Preferences** controls launch at login. The local build uses ad-hoc signing. Distribution signing and notarization remain open release work.

For offline CLI usage help, run `.build/debug/qcy-discovery --help`. The `scan`, `battery` and `noise` commands start interactive hardware sessions. Battery and noise operations require a model-matched selection. Use `noise` to read the state, then enter `normal`, `anc`, `transparency` or `read`. Return disconnects.

## Development


PairFree helped interpret JieLi framing and QCY settings. HciScope helped identify likely controller diagnostics. The project compared jieli-ota-linux's packet builder and transport with the capture. The [source review](docs/protocol.md#external-source-review) links the implementations and their licensing statements. Independently authored QCY-Mac source is licensed under the [MIT License](LICENSE). Third-party materials retain their applicable notices and terms.
