# Roadmap

1. **Checkpoint 1 · reviewed.** The initial capture establishes the GATT service, RCSP framing and a repeatable battery query.
2. **Checkpoint 2 · verified on macOS.** Discovery, notification subscription and clean disconnection succeeded with the audio endpoint available.
3. **First macOS battery read · verified.** One item 2F query produced a sequence-matched response containing three raw bytes. See [the experiment record](experiments.md).
4. **Noise control · accepted as Checkpoint 4.** EXP-003 established three fixed settings. The Mac read the current state and completed two idle cycles and one playback cycle, with audible confirmation for every change.
5. **Native menu bar app v0.1.0.** The first native app release passed its offline suite and the owner-reported exercised acceptance checks on one pair. Launch at login was not tested; these reports are not an instrumented app trace.
6. **Hardware-accepted macOS v0.1.0.** The stable baseline established the shared transport, codec, CLI and menu-bar application.
7. **EXP-004 · completed for app-exposed controls.** The Android QCY 4.0.7 capture maps the tested ANC scenes and Noisy/Commuting bars to item 17 fields; see [protocol evidence](protocol.md#exp-004--anc-scene-and-level-fields). Adaptive level range remains unknown. The app exposes no Transparency adjustment.
8. **Advanced model and CLI · implemented.** Typed settings, unknown-state retention, ACK/state confirmation and explicit diagnostic commands are covered by the current offline suite. The v0.2.1 application uses the shared transport and codec.
9. **EXP-005 · completed under ordinary audio connectivity.** All nine documented configurations were confirmed with matching ACKs/state reports and uninterrupted playback. The earlier BLE-only shutdown remains best explained by owner-reported five-minute automatic power-off without ordinary Bluetooth connection, but the original cause was not measured conclusively.
10. **Further experiments.** Battery zero/case semantics, identifier-only reconnection and broader compatibility remain open; public screenshots are now available in the README.

The sanitized v0.2.1 source is publicly published under the MIT License, and an ad-hoc signed arm64 application release is available from GitHub. Apple notarization and broader compatibility remain outside the verified scope.

## EXP-005 completion update

The resumed EXP-005 run superseded the earlier paused investigation. The owner-reported five-minute power-off without ordinary Bluetooth audio remains the leading, unmeasured explanation for the earlier shutdown. All nine configurations were later confirmed during continuous Mac playback with matching ACK/state evidence and uninterrupted audio; BLE reconnection retained state and Normal was restored. Identifier-only reconnection without advertisements remains untested. See [complete results](experiments.md#exp-005-resumed-with-ordinary-audio-connected).

## v0.2.0 GUI status

Checkpoint 6 introduced the typed SwiftUI menu-bar controls, device-authoritative confirmation and session-only ANC memory for the nine verified configurations. The implementation is now part of the v0.2.x public source.

The v0.2.0 GUI acceptance pass is complete by owner report. All nine configurations, memory behavior, uninterrupted audio, menu lifecycle, case recovery, Bluetooth recovery, relaunch and sleep/wake passed. Normal was restored. Launch at login and identifier-only reconnect remain open limitations.

## v0.2.1 · public source release and battery verification


On 2026-12-10, 31 offline tests passed (13 RCSP and 18 QCYKit), the CLI built, and the public arm64 Release app built with valid local signature and no restricted icon dependency. Bundle ID and Bluetooth description were verified. The owner confirmed the v0.2.1 hardware and UI results recorded in the acceptance record. Launch at login remains untested. See [acceptance record](experiments.md#v021-installed-application-acceptance--2026-12-10).

The owner accepted the neutral frosted panel and single-corner correction. The final modern-glass path has no redundant outer stroke, while selected controls remain blue and the battery threshold is green above 20% / red at or below 20%. These results are recorded in the public v0.2.1 source publication.

## Checkpoint 7 · Hardware-accepted macOS v0.2.0

The v0.2.0 implementation, offline tests and GUI acceptance documentation are preserved.

