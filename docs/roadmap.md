# Roadmap

1. **Checkpoint 1 · reviewed.** The initial capture establishes the GATT service, RCSP framing and a repeatable battery query.
2. **Checkpoint 2 · verified on macOS.** Discovery, notification subscription and clean disconnection succeeded with the audio endpoint available.
3. **First macOS battery read · verified.** One item 2F query produced a sequence-matched response containing three raw bytes. See [the experiment record](experiments.md).
4. **Noise control · accepted as Checkpoint 4.** EXP-003 established three fixed settings. The Mac read the current state and completed two idle cycles and one playback cycle, with audible confirmation for every change.
5. **Native menu bar app v0.1.0.** Rebuilt on 2026-12-09; all 14 offline tests passed; the Release app was locally installed. The owner reported the [GUI and hardware acceptance checklist](architecture.md#gui-and-hardware-acceptance-checklist) successful for the exercised items on one pair. Launch at login was skipped at the owner's request; these reports are not an instrumented app trace.
6. **Checkpoint 5 · Hardware-accepted macOS v0.1.0.** Committed locally as `05b70016efc18ed02dd93b36ff556b0efe6ba5a9`. The installed app remains the stable v0.1.0 baseline.
7. **EXP-004 · completed for app-exposed controls.** The Android QCY 4.0.7 capture maps the tested ANC scenes and Noisy/Commuting bars to item 17 fields; see [protocol evidence](protocol.md#exp-004-anc-scene-and-level-fields). Adaptive level range remains unknown. The app exposes no Transparency adjustment.
8. **Advanced model and CLI · implemented, uncommitted.** Typed settings, unknown-state retention, ACK/state confirmation and explicit diagnostic commands are covered by 20 offline tests. The v0.1.0 GUI remains unchanged.
9. **EXP-005 · paused.** Eight documented writes were confirmed by ACK and independent state reports. A reported actual shutdown prompt and link drop occurred after Commuting 2; the cause is unknown. Investigate before resuming writes. Remaining Commuting levels/downward transitions, Normal/Transparency transitions, persistence, playback, and controlled reconnect are incomplete. See the [partial record](experiments.md#exp-005-macos-advanced-anc-verification--paused-after-shutdown-event).

Source publication, a project license and any signed distribution release require separate maintainer decisions.

## EXP-005 completion update

The resumed EXP-005 run supersedes the paused status above. The owner reports automatic power-off after five minutes without a normal Bluetooth connection. The earlier BLE-only session lacked ordinary audio connectivity, making that behavior the leading explanation for the shutdown, not a measured causal determination. All nine documented configurations were verified during continuous Mac playback: 11 resumed writes received success ACKs and matching independent state reports, and the owner confirmed audible changes and uninterrupted playback after each. The first BLE session lasted 321.6 seconds with no shutdown; controlled BLE reconnection retained Noisy 3. Normal was restored and audibly confirmed at the end. Battery raw fields remained `100,100,0`. All 20 offline tests and CLI/Release builds pass. The shared retrieval improvements remain available; reconnect solely by identifier without advertisements remains untested. The installed v0.1.0 app is unchanged and all implementation/documentation changes remain uncommitted. SwiftUI integration can now be planned after review, with the persistence and compatibility limits documented in the complete experiment record. See [complete results](experiments.md#exp-005-resumed-with-ordinary-audio-connected).

## v0.2.0 GUI status

Checkpoint 6 is committed locally as `38ddb57b5f91a478630cd4fc29b48b863f043e1e`. The advanced SwiftUI menu-bar controls are implemented but uncommitted, offline-tested and not installed. They are limited to the nine verified configurations, use device-authoritative confirmation and session-only ANC memory, and await a dedicated hardware acceptance pass. The original 20-test baseline remains green, with one new regression test (21 current); the installed v0.1.0 app remains the baseline.

The v0.2.0 GUI acceptance pass is now complete by owner report. The local v0.2.0 bundle replaced v0.1.All nine configurations, memory behavior, uninterrupted audio, menu lifecycle, case recovery, Bluetooth recovery, relaunch and sleep/wake passed. Normal was restored. The implementation remains uncommitted for final review; launch at login and identifier-only reconnect remain open limitations.

## v0.2.1 · installed interface and battery verification (review)


On 2026-12-10, 31 offline tests passed (13 RCSP and 18 QCYKit), the CLI built, and the public arm64 Release app built with valid local signature and no restricted icon dependency. Bundle ID, version and Bluetooth description were verified. The installed private visual build was reviewed separately; the public target does not publish its artwork. The owner confirmed the v0.2.1 hardware and UI results recorded in the acceptance record. Launch at login remains untested. See [acceptance record](experiments.md#v021-installed-application-acceptance--2026-12-10).

The owner then accepted the neutral frosted panel and single-corner correction. The final modern-glass path has no redundant outer stroke, while selected controls remain blue and the battery threshold is green above 20% / red at or below 20%. Checkpoint 8 is ready for review with changes intentionally uncommitted.

## Checkpoint 7 · Hardware-accepted macOS v0.2.0

The v0.2.0 implementation, offline tests and GUI acceptance documentation are preserved.

