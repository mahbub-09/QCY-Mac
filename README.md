<div align="center">

<img src="docs/assets/branding/QCY-Mac-Updated.png" alt="QCY-Mac application icon" width="112">

# QCY-Mac

### Native control for your QCY earbuds on macOS

An unofficial native macOS menu bar companion for the QCY MeloBuds N20 Pro. QCY-Mac keeps ordinary Bluetooth audio in macOS while providing verified battery reads and noise-control commands through Bluetooth Low Energy.

[![Version](https://img.shields.io/badge/version-0.2.1-2563eb)](CHANGELOG.md) [![Platform](https://img.shields.io/badge/platform-macOS-111827)](docs/hardware.md) [![Swift](https://img.shields.io/badge/Swift-5.9%2B-f05138)](Package.swift) [![Tests](https://img.shields.io/badge/offline%20tests-31%20passing-16a34a)](docs/architecture.md) [![License](https://img.shields.io/badge/license-MIT-16a34a)](LICENSE)

[Features](#features) · [Install](#installation) · [Quick start](#quick-start) · [Architecture](#how-it-works) · [Testing](#testing-and-validation) · [Limitations](#known-limitations) · [Contributing](CONTRIBUTING.md)

</div>

## Download v0.2.1 preview

Download the [QCY-Mac v0.2.1 — Initial Public Preview](https://github.com/smmahbub09/QCY-Mac/releases/tag/v0.2.1) for Apple Silicon Macs:

- [QCY-Mac-v0.2.1-arm64.zip](https://github.com/smmahb09/QCY-Mac/releases/download/v0.2.1/QCY-Mac-v0.2.1-arm64.zip)
- [SHA256SUMS.txt](https://github.com/smmahb09/QCY-Mac/releases/download/v0.2.1/SHA256SUMS.txt)

Verify the download with `shasum -a 256 -c SHA256SUMS.txt`, extract `QCY-Mac.app` to `~/Applications`, and open it. This is an ad-hoc signed, non-notarized preview; macOS may show a warning and require **Open Anyway** under System Settings → Privacy & Security. Bluetooth access must be approved when requested. The verified hardware scope is one QCY MeloBuds N20 Pro pair on firmware V2.2.11; source builds remain available below.

## Overview

QCY-Mac exists for the moment when your earbuds are already paired to a Mac for audio and you want to change noise control or check battery without reaching for your phone. The menu bar application uses the same experimentally verified RCSP exchanges as the diagnostic CLI, carried over CoreBluetooth.

This is an independent project. It is not affiliated with, endorsed by, or sponsored by QCY. Hardware support is intentionally narrow: the reported results apply to one QCY MeloBuds N20 Pro pair on firmware V2.2.11.

## Features

- Native SwiftUI menu bar application with a monochrome `waveform` status symbol.
- Explicit device selection, Bluetooth permission guidance, reconnect handling and confirmed-state feedback.
- Nine hardware-verified noise configurations:
  - Normal
  - Transparency
  - Adaptive ANC
  - Noisy ANC levels 1–3
  - Commuting ANC levels 1–3
- Individual Left and Right battery percentages from verified nonzero readings.
- Battery reads after connection, each panel opening, reconnect/wake, and every 30 seconds while connected.
- Freshness handling that avoids presenting stale values as current; raw zero remains ambiguous.
- Green battery bars above 20% and red bars at or below 20% for verified percentage readings.
- Session memory for the last confirmed ANC scene and Noisy/Commuting levels.
- Native Liquid Glass on macOS 26 and later with a material-based fallback for the macOS 13 deployment target.
- Original QCY-Mac application artwork bundled automatically in every build, with the same icon available in Finder, Spotlight and the app interface.
- Optional menu bar display of individual Left and Right percentages.
- Diagnostic CLI for discovery, read-only inspection, battery reads and verified noise-control workflows.

Launch at login is implemented as a system preference, but it has not been hardware-accepted. touch controls and firmware management are not supported.

## Supported devices and compatibility

| Area | Verified scope |
| --- | --- |
| Earbuds | One QCY MeloBuds N20 Pro pair |
| Firmware | V2.2.11 |
| Mac hardware | Apple Silicon development and hardware testing |
| Deployment target | macOS 13 or later at build configuration level |
| Liquid Glass | macOS 26 and later |
| Intel Macs | Unverified |
| Older macOS runtimes | Unverified beyond the deployment target |
| Other QCY models or firmware | Unverified |

The deployment target tells Xcode which systems may build or launch the binary; it is not a claim that every supported deployment combination has been hardware-tested.

## Screenshots

These captures show the public-safe v0.2.1 interface with the verified N20 Pro workflow.

<p>
  <img src="docs/assets/screenshots/main-dark.png" alt="QCY-Mac connected in Dark appearance with ANC, Noisy level 3 and Left and Right battery percentages" width="360">
  <img src="docs/assets/screenshots/main-light.png" alt="QCY-Mac connected in Light appearance with ANC, Noisy level 3 and Left and Right battery percentages" width="360">
</p>
<p><em>Dark appearance</em> · <em>Light appearance</em></p>

The panel uses native appearance-aware surfaces, confirmed blue selection states and compact individual battery cards.

## Installation

The preview ZIP above is the quickest installation path. Users who prefer a reproducible source build can follow the instructions below.

### Requirements

- macOS with Xcode and its command-line tools.
- Apple Silicon is the tested development environment.
- Recorded toolchain: Xcode 27.2, Swift 6.4.2 and macOS 27.2.1.
- A QCY MeloBuds N20 Pro pair paired normally in macOS Bluetooth settings.

### Build, test and install

```sh
git clone https://github.com/smmahbub09/QCY-Mac.git
cd QCY-Mac

swift test
swift build --product qcy-discovery

xcodebuild \
  -project QCY-Mac.xcodeproj \
  -scheme QCY-Mac \
  -configuration Release \
  -arch arm64 \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=YES \
  build

mkdir -p "$HOME/Applications"
ditto build/Build/Products/Release/QCY-Mac.app "$HOME/Applications/QCY-Mac.app"
open "$HOME/Applications/QCY-Mac.app"
```

The local build is ad hoc signed, like the preview release. Developer ID signing and notarization are not provided. Do not disable Gatekeeper globally. Quit the existing copy before updating and keep only one `QCY-Mac.app` bundle in the Applications folder.

The app requests Bluetooth permission through `NSBluetoothAlwaysUsageDescription`. Approve the request in System Settings → Privacy & Security → Bluetooth when macOS presents it.

### Application artwork

The repository includes the original QCY-Mac application icon as `App/Resources/QCY-Mac-Updated.icns`; Xcode bundles it automatically, so normal builds require no post-build customization. The companion PNG is included for project documentation. The artwork was created specifically for this project using ChatGPT image generation. It is not an Apple or QCY trademark and does not imply affiliation with OpenAI, Apple or QCY; redistribution is permitted to the extent applicable rights allow.

## Quick start

1. Pair both earbuds with macOS using Bluetooth settings.
2. Select the earbuds as the Mac audio output and start audio if desired.
3. Close the official QCY app and other QCY control sessions.
4. Launch QCY-Mac and click the waveform menu bar item.
5. Choose **Connect**, grant Bluetooth permission if prompted, and select the recognized N20 Pro pair.
6. Wait for the connection, current noise state and Left/Right battery values.
7. Choose Normal, Transparency or ANC. For ANC, choose Adaptive, Noisy or Commuting and then a verified level where shown.
8. Wait for the pending state to become confirmed before making another change.

The Settings panel exposes the launch-at-login preference and menu-bar battery display mode. Launch at login remains untested.

<p>
  <img src="docs/assets/screenshots/settings-dark.png" alt="QCY-Mac Settings panel in Dark appearance" width="360">
  <img src="docs/assets/screenshots/settings-light.png" alt="QCY-Mac Settings panel in Light appearance" width="360">
</p>
<p><em>Settings in Dark and Light appearances</em></p>

macOS audio Bluetooth and QCY-Mac BLE control are separate connections. The earbuds can remain the Mac audio output while QCY-Mac performs its control exchange. A competing QCY controller should be closed during a control session.

## How it works

```mermaid
flowchart LR
    UI[SwiftUI MenuBarExtra] --> S[EarbudSession]
    CLI[qcy-discovery CLI] --> K[QCYKit]
    S --> K
    K --> B[BluetoothLink / CoreBluetooth]
    K --> R[RCSP codec and transactions]
    B --> E[QCY MeloBuds N20 Pro]
    R --> E
```

`EarbudSession` owns connection state, device selection, refresh scheduling, pending commands and confirmed state. `QCYKit` shares the CoreBluetooth transport between the app and CLI. RCSP validates framing, sequence matching, acknowledgements and independent device-state reports. The application only exposes the documented model-specific commands. Detailed wire evidence and uncertainty remain in [docs/protocol.md](docs/protocol.md) and [docs/experiments.md](docs/experiments.md).

## Diagnostic CLI

Build the CLI with `swift build --product qcy-discovery`; the executable is `.build/debug/qcy-discovery`.

```sh
.build/debug/qcy-discovery --help
.build/debug/qcy-discovery status
.build/debug/qcy-discovery scan
.build/debug/qcy-discovery battery
.build/debug/qcy-discovery noise
```

The interactive `noise` workflow reads the current item 17 configuration and accepts `normal`, `transparency`, `adaptive`, `noisy 1`, `noisy 2`, `noisy 3`, `commuting 1`, `commuting 2` and `commuting 3`. `anc` is retained as an Adaptive alias. A setting is treated as complete only after a matching success acknowledgement and independent state notification. `inspect` is read-only and intended for controlled diagnostics; it must not be used with a competing QCY controller.

Keep ordinary Mac audio connected during coexistence checks. Select only the recognized N20 Pro. Do not infer or transmit undocumented commands from upstream projects.

## Testing and validation

Automated validation is offline and does not require earbuds:

```sh
swift test
swift build --product qcy-discovery
```

The current baseline is 31 passing tests: 13 RCSP tests and 18 QCYKit tests. The arm64 Release application also builds successfully without the private icon asset. These are local checks; no CI workflow is configured.

Hardware acceptance was performed by owner report on the one identified N20 Pro pair. All nine noise configurations, ANC scene/level memory, uninterrupted audio during changes, BLE reconnect, charging-case recovery, Bluetooth off/on, sleep/wake, quit/relaunch, appearance and error handling were accepted for the exercised checks. Automated tests and owner observations are distinct evidence types.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Earbuds do not appear | Pair them in macOS Bluetooth settings, keep them powered on, and select the recognized N20 Pro from the chooser. |
| Bluetooth permission error | Approve QCY-Mac under System Settings → Privacy & Security → Bluetooth, then relaunch the app. |
| No control connection | Keep the earbuds connected as ordinary Mac audio and close the official QCY app or other QCY controllers. |
| Battery value missing or stale | Keep the control link connected and reopen the panel. Zero and unavailable values are intentionally not converted into percentages. |
| ANC selection remains pending | Wait for the acknowledgement and independent state report. If it fails, return to Normal and reconnect before retrying. |
| An older app opens | Quit all copies and keep only `~/Applications/QCY-Mac.app`; rebuild or launch the intended bundle by its exact path. |
| Unexpected disconnection | Check Mac Bluetooth and audio state, then reconnect from the menu. Do not run competing BLE sessions. |

## Known limitations

- Hardware testing covers only one QCY MeloBuds N20 Pro pair on firmware V2.2.11.
- Other QCY models and firmware are unverified.
- Launch at login exists but remains untested.
- Live hardware validation of the red battery bar at or below 20% is pending.
- Raw zero and charging-case battery semantics remain unresolved.
- Identifier-only reconnection without advertisements remains unverified.
- Touch controls and firmware management are not supported.
- Older macOS runtimes and Intel Macs remain unverified.

## Roadmap

- [x] Publish the sanitized v0.2.1 source and documentation.
- [x] Verify the nine supported noise-control configurations on the known pair.
- [x] Add individual Left/Right battery presentation and automatic refresh.
- [x] Capture public-safe application screenshots.
- [ ] Validate launch at login on the target Mac.
- [ ] Investigate battery zero and charging-case semantics.
- [ ] Verify additional devices and macOS/Intel combinations.
- [x] Publish the ad-hoc signed arm64 v0.2.1 release; Apple notarization remains unavailable.
- [x] Establish the original QCY-Mac application branding in the public source and release.

No dates or compatibility promises are attached to incomplete items.

## Documentation index

| Document | Purpose |
| --- | --- |
| [Architecture](docs/architecture.md) | Components, state model and acceptance checklist |
| [Protocol reference](docs/protocol.md) | Sanitized RCSP and BLE evidence with uncertainty notes |
| [Experiments](docs/experiments.md) | Controlled research procedures and hardware observations |
| [Hardware](docs/hardware.md) | Tested model, firmware and development environment |
| [Roadmap](docs/roadmap.md) | Completed work and open investigations |
| [CHANGELOG.md](CHANGELOG.md) | Version history |
| [CONTRIBUTING.md](CONTRIBUTING.md) | Contribution and privacy guidance |
| [LICENSE](LICENSE) | MIT license |

## Contributing

Useful contributions include reproducible bug reports, compatibility observations, documentation improvements, test improvements and carefully validated protocol research. Please do not publish raw captures, Android reports, Bluetooth addresses, peripheral identifiers, credentials or private screenshots in issues or pull requests. Read [CONTRIBUTING.md](CONTRIBUTING.md) before changing the transport or protocol.

## Acknowledgements and disclaimer

QCY-Mac is unofficial and is not affiliated with or endorsed by QCY. QCY and MeloBuds are their respective trademarks. PairFree, HciScope and jieli-ota-linux were consulted for comparison and licensing review; no third-party source is vendored. See the [protocol source review](docs/protocol.md#external-source-review) for links and details.

QCY-Mac is released under the [MIT License](LICENSE).
