# Hardware and build environment

The physical test record covers one QCY MeloBuds N20 Pro pair on firmware **V2.2.11**. Product ID **32889 (0x8079)** identifies the model. The verified advertisement prefix is **1C 52 80 79**. These are model-level values shared by compatible units.

The official Android app and Bluetooth HCI logging provided the reference traffic. ADB collection worked without root. The CLI subsequently exchanged packets with the physical earbuds over CoreBluetooth. The owner reported successful menu bar app acceptance for the exercised items; launch at login was skipped. See the [acceptance record](architecture.md#gui-and-hardware-acceptance-checklist) for its evidence boundary.

| Tool or platform | Observed development environment |
|---|---|
| Architecture | Apple silicon, arm64 |
| macOS / Xcode | 27.2.1 / 27.2 |
| Swift | 6.4.2 |
| Git | 2.54.0 |
| TShark | 5.0.0 |
| Android / Platform Tools | Android 16 / ADB 37.0.3 |

The application deployment target is macOS 13. The recorded tests establish behavior on the development configuration only. Android, ADB and TShark are research tools and are optional for application builds.

Compatibility boundary: hardware testing covers only the N20 Pro pair and firmware listed above on Apple Silicon. Intel Macs, older macOS runtimes beyond the deployment target, other QCY models and other firmware have not been verified. A deployment target is a build/runtime setting, not a hardware compatibility claim.

## Resume environment verification · 2026-12-09

| Tool | Result |
|---|---|
| Xcode / xcodebuild | Available, Xcode 27.2 (27B52) |
| Swift | Available, 6.4.2 |
| Git | Available, 2.54.0 |
| Homebrew | Available, 7.0.19 |
| Python | Available, 3.15.2 |
| ADB | Available, Android Debug Bridge 1.0.41 |
| TShark | Available, 5.0.0 |
| GitHub CLI | Available, 2.106.1 |

All requested tools were present; nothing was installed. Source, XCTest files, protocol documentation and the private captures directory remain present. At the initial environment check, raw capture contents were not inspected; later review of an extracted stream was done under the separately authorized EXP-004 procedure below. The local CLI rebuilt, all 14 tests passed, and the native Release app was installed in the user's Applications folder. The working tree was already modified before the build; generated products for this verification were kept in a temporary directory.

## EXP-004 Android capture · 2026-12-09

The owner reported Android 16, QCY app 4.0.7 and Bluetooth HCI snoop logging enabled; the phone was connected to this Mac through wireless ADB debugging. Android did not expose a filtered-mode choice in the reported UI. The shell could not read the system snoop path directly, so the owner authorized a bug report and the existing extractor selected the capture member. The raw archive and extracted capture were kept local under ignored research paths. The archive was not manually opened; only the extractor inspected it to select/extract the snoop stream. The extracted packet data was analyzed offline with the existing TShark script. See [EXP-004](experiments.md#exp-004-anc-scenes-and-transparency-adjustments).

This capture review supersedes the earlier resume note that the private captures were not opened: an extracted local snoop stream was subsequently inspected for this authorized experiment. No phone configuration was changed by ADB, and no MAC protocol command was sent during EXP-004.

## EXP-005 macOS verification · 2026-12-09

The CLI was denied Bluetooth access only when run inside the workspace sandbox; an authorized run outside the sandbox reported authorization allowed and Bluetooth powered on. A scan while the earbuds were connected to Mac audio found no model advertisement. After the owner disconnected the audio endpoint, the CLI matched the verified N20 Pro product advertisement and connected over A002. Android QCY was closed/disconnected, and the installed QCY-Mac app was quit. The initial audio-playback check was owner-confirmed. No competing control session was present.

The CLI built successfully, all 20 offline tests passed (12 RCSP and 8 shared session tests), and the updated native application source built successfully into temporary DerivedData; the installed v0.1.0 app was not changed. CLI usage is documented in [README](../README.md#build-and-install).

Eight advanced writes were accepted with status-00 ACKs and matching independent state notifications. ACK latency ranged 43.9–72.8 ms (mean 56.4 ms); state notifications arrived 882.6–1411.0 ms after submission (mean 1218.8 ms). After the Commuting 2 confirmation, the CLI link disconnected. The owner reports hearing an actual shutdown voice prompt and manually powering the earbuds on; the earbuds then automatically reconnected to Mac audio. A subsequent CLI state read reported Commuting 2, though its ordering relative to manual power-on was not established. The shutdown cause is unknown. No settings were sent after the incident. EXP-005 remains partial and paused; further live writes require a separate decision after review of this event.

## EXP-005 completion update

The resumed EXP-005 run supersedes the paused status above. The owner reports automatic power-off after five minutes without a normal Bluetooth connection. The earlier BLE-only session lacked ordinary audio connectivity, making that behavior the leading explanation for the shutdown, not a measured causal determination. All nine documented configurations were verified during continuous Mac playback: 11 resumed writes received success ACKs and matching independent state reports, and the owner confirmed audible changes and uninterrupted playback after each. The first BLE session lasted 321.6 seconds with no shutdown; controlled BLE reconnection retained Noisy 3. Normal was restored and audibly confirmed at the end. Battery raw fields remained `100,100,0`. All 20 offline tests and CLI/Release builds pass. The shared retrieval improvements remain available; reconnect solely by identifier without advertisements remains untested. The installed v0.1.0 app is unchanged and all implementation/documentation changes remain uncommitted. SwiftUI integration can now be planned after review, with the persistence and compatibility limits documented in the complete experiment record. See [complete results](experiments.md#exp-005-resumed-with-ordinary-audio-connected).

The owner subsequently accepted the locally installed v0.2.0 GUI on the same pair. All nine noise configurations, session memory, uninterrupted playback, menu lifecycle and reconnect recovery passed by owner report. Launch at login and identifier-only reconnection remain untested; battery values remain raw wire bytes.


EXP-002 resumed with wireless ADB reachable and HCI snoop logging reported Enabled. The direct snoop path remained unreadable; the approved bug-report extractor produced a private local capture. In the first unequal comparison, the owner-reported Android labels were Left 50%, Right 70%; Android captures and the Mac read-only CLI both returned `50,70,0`. In the reverse comparison, the owner reported Left 100% / Right 50%; with Mac audio connected and the phone app disconnected, the CLI returned `100,50,0`. The owner confirmed audio was uninterrupted during the 6.7-second BLE interval. These two comparisons verify the first two battery fields as Left and Right on this pair. Byte three, zero versus unavailable, quantization, reporting delay, case readings and complete one-side-in-case behavior remain unverified.
