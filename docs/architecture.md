# QCY-Mac application architecture

The Xcode application target links the local Swift package. The CLI and menu bar app use the same two modules for hardware access.

| Component | Responsibility |
|---|---|
| App/QCYMacApp.swift | SwiftUI MenuBarExtra, waveform menu-bar mark, application icon presentation, confirmed/pending noise controls, battery presentation, Liquid Glass surfaces and preferences |
| Sources/QCYKit/BluetoothLink.swift | Main-queue CoreBluetooth discovery, model-prefix matching, service-scoped endpoint validation, notification subscription, write capacity and disconnection |
| Sources/QCYKit/EarbudSession.swift | App connection state, bounded timers, reconnect policy, serialized transactions and published UI state |
| Sources/RCSP | One wire codec with battery transactions and typed, evidence-limited noise configurations; state reports remain independent from command ACKs |
| Sources/QCYKit/BatteryValuePresentation.swift | Tested Left/Right percentage and menu-bar formatting; keeps zero and unknown values raw |
| Sources/QCYDiscovery | Interactive diagnostic CLI with status, scan, battery and explicit advanced noise-control workflows |

## From Connect to the first reading

Launching the app creates its session model. Clicking Connect initializes CoreBluetooth and starts a ten-second scan once the adapter is ready. Only manufacturer advertisements matching the captured N20 Pro prefix enter the pick list. The picker shows a session number, advertised name and signal strength. Multiple pairs may advertise identical names. Move other pairs out of range if the target is ambiguous. Selection binds one in-memory CoreBluetooth UUID to this session.

The link connects to the chosen peripheral, validates the write and notification properties on the same A002 service, and subscribes. Only a successful subscription starts the first state read. The battery read follows. While connected, a 30-second timer requests another battery reading. If a transaction is busy, one deferred poll is coalesced. Each command receives a new sequence. Write capacity, responses and confirmations have ten-second deadlines.

## What the controls show

The menu reads only confirmed noise state. Changing mode sends one of the three fixed EXP-003 values. A status-zero reply matching the command sequence advances the pending indicator. Only a subsequent item 17 notification carrying the requested three bytes completes the transition. Its sequence belongs to the earbuds. Unsolicited item 17 reports also update the displayed mode while idle or polling. Unsupported mode values clear the highlight. Timeouts, rejections and malformed responses produce visible feedback. The app never replays a mode change during recovery.

The shared protocol library now models only nine app-observed settings: Normal, Transparency, Adaptive, and levels 1–3 for Noisy and Commuting. It preserves unrecognized reported bytes as an unknown state. Outgoing typed settings cannot express undocumented combinations.

The decoder retains battery bytes in wire order. EXP-002 verified that the first two fields are direct Left and Right percentages for observed nonzero values on this unit; zero and the third field remain ambiguous. The UI applies those labels without changing the transport representation.

## Connection lifetime

A lost connection clears battery, confirmed mode and in-flight commands. The session can make up to three automatic reconnect attempts, delayed by 2, 5 and 15 seconds. Each attempts a bounded scan for the previously selected peripheral. A manual Connect starts a new selection and retry budget. Sleep closes the BLE session; wake resumes discovery only if the owner had requested a connection. Radio unavailability suspends communication. The powered-on callback starts a fresh link. Callbacks from a replaced link cannot affect the new session. Disconnect and Quit cancel pending work. The app has no audio routing or playback controls.

Launch at login uses the native ServiceManagement main-app registration. Preferences reflects the system status and offers Login Items settings when approval is required. The Release artifact uses ad-hoc signing and is intended for local use. Publish reviewed source separately from build products, which can embed development paths. Distribution signing and notarization are outside this build.

## v0.2.1 panel presentation and battery refresh

The panel keeps the compact hierarchy from the supplied design: application icon or system fallback and connection header, equal Left/Right battery cards, three noise-mode controls, confirmed ANC scene and level selectors, and a small footer. It does not display a battery timestamp or manual refresh button. Individual values remain unavailable/raw when data is not current; no case field is shown.

Battery reads run after successful notification subscription and initial device-state read, every 30 seconds while connected, and once per visible panel appearance. `MenuPanel.onAppear` is gated by a visibility state and reset on `onDisappear`, so ordinary SwiftUI body updates do not trigger repeated reads. A busy battery transaction absorbs another refresh request. A busy noise transaction records one deferred poll, started on completion. Panel opening while disconnected is a no-op and never reconnects a manually disconnected device. Reconnect and wake use the same subscription path, creating one timer and a new initial read. The model tests cover the scheduling and coalescing; UI opening behavior remains a manual preview acceptance item.

On macOS 26 and later, the panel and selected segments use SwiftUI `glassEffect` within `GlassEffectContainer`. The deployment target stays macOS 13; older systems use native materials and subtle shape fills. Reduce Transparency switches to opaque system-window surfaces, and Reduce Motion disables the selection animations. System appearance is respected; the panel follows Dark mode without forcing a global appearance. The status item remains a separate monochrome waveform SF Symbol. A restricted local ICNS can be used for private visual review but is ignored and not required by the committed target; otherwise macOS supplies the standard application icon and `NSApp.applicationIconImage` remains the single UI source.

The arm64 Release bundle has been built and signed locally; bundle ID, version and Bluetooth usage description were verified. The previously installed private visual-acceptance build used the local ICNS, but the public target deliberately omits that restricted resource and remains buildable with the system fallback icon. `scripts/apply-local-icon.sh` can apply a private icon after a local build without changing source files. The owner confirmed the monochrome waveform menu-bar glyph. Spotlight opened the installed v0.2.1 app and showed the disconnected interface.

The final v0.2.1 visual refinement removes the explicit outer stroke from the macOS 26+ `glassEffect` panel path so the native glass edge is not doubled at the four corners. Selected controls retain their independent blue glass surfaces. Battery bars use green for verified values above 20% and red for verified values at or below 20%; zero remains ambiguous and does not become a percentage bar.

## GUI and hardware acceptance checklist

The owner authorized testing with the previously verified N20 Pro battery and noise commands. Record each result only after direct observation or owner confirmation. The fresh app is installed in the user's Applications folder. On 2026-12-09 the owner confirmed the icon, disconnected panel, connection, mode/battery display, repeated switching, audio continuity, polling, reconnection, lifecycle, appearance and error handling. Launch at login was skipped at the owner's request. See [experiment record](experiments.md#owner-reported-app-acceptance--2026-12-09) for the evidence boundary.

1. [x] Menu bar headphones icon visible (owner confirmation, 2026-12-09).
2. [x] Disconnected panel and Connect option visible (owner confirmation, 2026-12-09).
3. [x] Bluetooth authorization and access sufficient for connection (owner report, 2026-12-09).
4. [x] Earbuds discovered (owner report that connection succeeded, 2026-12-09).
5. [x] Device selected (owner report that connection succeeded, 2026-12-09).
6. [x] BLE connection succeeded (owner report, 2026-12-09).
7. [x] Notification subscription confirmed indirectly by connection data display (owner report, 2026-12-09).
8. [x] Current noise mode displayed (owner report, 2026-12-09).
9. [x] Battery information displayed (owner report, 2026-12-09; raw value not transcribed here).
10. [x] Normal mode selected and confirmed in the panel (owner report, 2026-12-09).
11. [x] ANC selected and confirmed in the panel (owner report, 2026-12-09).
12. [x] Transparency selected and confirmed in the panel (owner report, 2026-12-09).
13. [x] Two cycles through the three modes completed; final mode Normal (owner report, 2026-12-09).
14. [x] Mode switching during audio; playback continued without interruption (owner report, 2026-12-09).
15. [x] Raw battery hex bytes observed after the closed-panel wait (owner report, 2026-12-09).
16. [x] Menu closed for the polling wait and reopened; session remained connected (owner report, 2026-12-09).
17. [x] Earbuds disconnected and the app reconnected automatically (owner report, 2026-12-09).
18. [x] Charging case removal led to automatic reconnection and restored the previous mode (owner report, 2026-12-09).
19. [x] Bluetooth off/on restored the connection without restarting the app (owner report, 2026-12-09).
20. [x] After Mac sleep/wake, the app reconnected without problem (owner report, 2026-12-09).
21. [—] Launch at login skipped at owner request; leave disabled (2026-12-09).
22. [x] Quit and relaunch; app reconnected successfully (owner report, 2026-12-09).
23. [x] Light and dark appearance check completed (owner confirmation, 2026-12-09).
24. [x] Bluetooth-unavailable feedback and recovery worked without issue (owner report, 2026-12-09); missing GATT, rejection, malformed response and timeout paths are covered by offline mock tests.

Do not repeat a protocol command to test an error condition unless its wire behavior is already captured. Use mock transport for injected rejection/timeout cases. Any live selection or command must remain on the explicitly selected, model-matched N20 Pro.

## Current noise-control scope

The v0.1.0 application remains limited to the three accepted fixed modes: Normal, ANC and Transparency. EXP-004 was an Android-app capture investigation only; no application code or macOS command set changed. Although item 17 scene and bar fields were observed on the N20 Pro, advanced ANC controls are deferred until their evidence is reviewed and a separate implementation change is approved.

## Advanced diagnostic model (EXP-005)

The shared RCSP package now adds `NoiseLevel`, `NoiseConfiguration`, and `NoiseDeviceState`. The configuration enum contains only the nine values observed in EXP-003/004. Reads preserve unrecognized bytes as `.unknown([UInt8])`; unsupported values cannot be constructed as outgoing typed configurations. `AdvancedNoiseTransaction` correlates a response by opcode and sequence, records status, and does not confirm a setting until a later item 17 state notification matches the full requested tuple. The shared `EarbudSession` exposes methods for the typed configuration, but the menu UI does not call them. No raw command-entry path was added to the application.

The diagnostic CLI keeps the existing Bluetooth transport and interactive `noise` flow. After connecting to an explicitly selected model match, it reads the full current tuple. Accepted inputs are `read`, `normal`, `transparency`, `adaptive`, `noisy 1`, `noisy 2`, `noisy 3`, `commuting 1`, `commuting 2`, and `commuting 3`; `anc` remains a compatibility alias for Adaptive. It prints the request frame/sequence, ACK status and latency, and state notification and latency. See [README CLI instructions](../README.md#build-and-install).

EXP-005 verified eight writes with matching ACKs and state reports, but was paused after an owner-reported earbud shutdown prompt and a BLE disconnect following the Commuting 2 state confirmation. The first CLI run did not preserve the CoreBluetooth disconnection error; the shared transport now reports its domain and numeric code on unexpected drop, without logging device identifiers. The installed v0.1.0 application was not replaced or launched during testing. The cause is unknown; advanced controls must not be added to the menu until the incident is understood and the remaining hardware matrix is completed.

The shutdown follow-up adds a diagnostic `inspect` workflow with only battery/current-state reads, passive observation and retrieval counts. `BluetoothLink.retrieve` uses CoreBluetooth system-connected A002 retrieval and optional caller-supplied known identifiers; `connect` can retrieve a known identifier if it is absent from the discovery dictionary. Retrieval is not manufacturer verification. The installed GUI is unchanged, and its current reconnect workflow still expects a scan match. No persistent identifier store was added. The follow-up verified retrieval on an active link and audio coexistence in short sessions; reconnection solely by identifier without advertisements remains untested.

## EXP-005 completion update

The resumed EXP-005 run supersedes the paused status above. The owner reports automatic power-off after five minutes without a normal Bluetooth connection. The earlier BLE-only session lacked ordinary audio connectivity, making that behavior the leading explanation for the shutdown, not a measured causal determination. All nine documented configurations were verified during continuous Mac playback: 11 resumed writes received success ACKs and matching independent state reports, and the owner confirmed audible changes and uninterrupted playback after each. The first BLE session lasted 321.6 seconds with no shutdown; controlled BLE reconnection retained Noisy 3. Normal was restored and audibly confirmed at the end. Battery raw fields remained `100,100,0`. All 20 offline tests and CLI/Release builds pass. The shared retrieval improvements remain available; reconnect solely by identifier without advertisements remains untested. The installed v0.1.0 app is unchanged and all implementation/documentation changes remain uncommitted. SwiftUI integration can now be planned after review, with the persistence and compatibility limits documented in the complete experiment record. See [complete results](experiments.md#exp-005-resumed-with-ordinary-audio-connected).

## v0.2.0 menu-bar implementation (pending hardware acceptance)

The working-tree SwiftUI panel now presents Normal, ANC and Transparency. ANC expands to Adaptive, Noisy and Commuting; only Noisy and Commuting show neutral Level 1–3 controls. Adaptive has no intensity control and Transparency has no extra controls. A pending request is shown until a success acknowledgement and matching independent item 17 state notification arrive. Mismatches, rejection, timeout and unknown tuples remain visible as non-confirmed device state. The session remembers the last confirmed ANC scene and one level per adjustable scene, so returning to ANC requests the remembered tuple; the device remains authoritative and memory is not persisted.

The app invokes CoreBluetooth system-connected/known-peripheral retrieval before scanning and can fall back to a known identifier, while preserving the shared transport and avoiding competing sessions. Retrieval-by-identifier without an advertisement remains untested. This implementation is version 0.2.0, builds offline, does not replace the installed v0.1.0 app, and is intentionally uncommitted pending review and hardware acceptance. The original 20-test baseline remains green; one additional session-memory regression test brings the current total to 21.

## v0.2.0 GUI acceptance update

The v0.2.0 Release bundle was installed locally after the v0.1.0 bundle was verified and backed up privately. The owner reports successful GUI operation for all nine observed configurations, both downward intensity transitions, session restoration of Noisy Level 3 and Commuting Level 2, Transparency round-trip, raw battery display, menu close/reopen, charging-case recovery, Bluetooth off/on, quit/relaunch and sleep/wake recovery. Continuous Mac audio remained uninterrupted during the mode changes and Normal was restored at the end. Launch at login was skipped. Pending feedback, rejection, timeout, mismatch and unknown-state behavior remain supported by offline mocks rather than new GUI hardware failures.
