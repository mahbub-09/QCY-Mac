# QCY-Mac

QCY-Mac v0.2.1 development build is an unofficial native macOS menu bar companion for the **QCY MeloBuds N20 Pro, firmware V2.2.11**. It brings battery reads and noise control to the Mac while the earbuds serve as normal Bluetooth audio output. This is an independent project with no affiliation with or endorsement by QCY.

The diagnostic CLI successfully switched modes nine times on one physical pair. The listener confirmed the audible effect each time and uninterrupted music through the three playback transitions. The menu bar app builds and passes offline tests. The owner reported successful app acceptance on that pair for the exercised checks; launch at login was skipped. See the [acceptance checklist](docs/architecture.md#gui-and-hardware-acceptance-checklist) for evidence limits.

## Features

- A native waveform menu-bar item with explicit device selection, BLE connection status and reconnection.
- Left and Right battery percentages with automatic reads after connection, when the panel opens, after reconnect/wake and every 30 seconds while connected. Fresh values stay visible during refresh; stale values are not represented as current. Two unequal app-versus-packet comparisons verified side mapping and observed nonzero values. A raw zero is kept distinct from a percentage until zero/unavailable semantics are verified; field three remains unknown.
- Normal, ANC and Transparency controls. The menu keeps a change pending until the earbuds acknowledge the command and report the requested state.
- A native menu-bar waveform symbol and Liquid Glass panel on macOS 26 or later, with material-based fallback on older supported versions. A private local ICNS may be supplied for visual acceptance, but it is excluded from the committed source; builds without it use the standard macOS application icon.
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

Quit a running copy before updating. Click the waveform icon, choose **Connect** and grant Bluetooth access if prompted. Select your pair and wait for the mode and battery fields. **Settings** controls the menu-bar battery display and launch-at-login preference. The local build uses ad-hoc signing. Distribution signing and notarization remain open release work.

For offline CLI usage help, run `.build/debug/qcy-discovery --help`. The `scan`, `battery` and `noise` commands start interactive hardware sessions. Battery and noise operations require a model-matched selection. `noise` reads the complete current item 17 configuration after connecting, then accepts `battery`, `read`, `normal`, `transparency`, `adaptive`, `noisy 1`, `noisy 2`, `noisy 3`, `commuting 1`, `commuting 2`, or `commuting 3`. The legacy `anc` input remains an alias for Adaptive. Each write is complete only after both a matching success acknowledgement and a matching independent state notification. Return disconnects. The debugging CLI is not exposed from the graphical application.

## Development


PairFree helped interpret JieLi framing and QCY settings. HciScope helped identify likely controller diagnostics. The project compared jieli-ota-linux's packet builder and transport with the capture. The [source review](docs/protocol.md#external-source-review) links the implementations and their licensing statements. Independently authored source is released under the [MIT License](LICENSE); no third-party source is vendored.

For the EXP-005 read-only investigation, use `.build/debug/qcy-discovery inspect` while ordinary Mac audio remains connected and other QCY controllers are closed. The CLI includes system-connected A002 peripherals and fresh advertisements; retrieval alone does not verify the model. Select only the known N20 Pro. It sends one battery query after subscription, then accepts `battery`, `read` (full current noise tuple), `retrieve` (counts only, no identifiers), or `observe` (60 seconds without application writes). Return closes the local BLE link. This workflow has no noise-setting command.

The `noise` workflow also includes CoreBluetooth retrieval and battery reads; keep ordinary Mac audio connected and other QCY controllers closed throughout testing. EXP-005 verified audio/BLE coexistence beyond five minutes; see the experiment record for evidence and limits.

The v0.2.1 Release app is installed locally at `~/Applications/QCY-Mac.The installed app was tested on the verified N20 Pro pair: all nine noise configurations were confirmed in the interface, with owner-reported audible changes and uninterrupted playback. Noisy and Commuting level memory restored prior values, Normal was restored, and BLE disconnect/reconnect preserved audio. Spotlight was confirmed to launch version 0.2.1. Launch at login remains untested. See the [acceptance record](docs/experiments.md#v021-installed-application-acceptance--2026-12-10). The restricted ICNS remains local and is not part of the committed build.

### Optional local application icon

The public target builds without a custom application icon. To apply a private ICNS only to a local Release bundle, build normally and run:

```sh
scripts/apply-local-icon.sh /path/to/QCY-Mac.app /path/to/private/QCY-Mac.icns
```

The helper copies the supplied icon into the built bundle, adds `CFBundleIconFile`, re-signs the local bundle ad hoc and leaves the source tree unchanged. Do not add the icon to Git or use this step for publication.
