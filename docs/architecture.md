# QCY-Mac v0.1.0

The Xcode application target links the local Swift package. The CLI and menu bar app use the same two modules for hardware access.

| Component | Responsibility |
|---|---|
| App/QCYMacApp.swift | SwiftUI MenuBarExtra, connection picker, confirmed/pending noise controls, raw battery fields, preferences and application lifecycle |
| Sources/QCYKit/BluetoothLink.swift | Main-queue CoreBluetooth discovery, model-prefix matching, service-scoped endpoint validation, notification subscription, write capacity and disconnection |
| Sources/QCYKit/EarbudSession.swift | App connection state, bounded timers, reconnect policy, serialized transactions and published UI state |
| Sources/RCSP | One wire codec with battery and noise transactions, including the independent unsolicited item 17 report |
| Sources/QCYDiscovery | Interactive diagnostic CLI with its existing status, scan, battery and noise workflows |

## From Connect to the first reading

Launching the app creates its session model. Clicking Connect initializes CoreBluetooth and starts a ten-second scan once the adapter is ready. Only manufacturer advertisements matching the captured N20 Pro prefix enter the pick list. The picker shows a session number, advertised name and signal strength. Multiple pairs may advertise identical names. Move other pairs out of range if the target is ambiguous. Selection binds one in-memory CoreBluetooth UUID to this session.

The link connects to the chosen peripheral, validates the write and notification properties on the same A002 service, and subscribes. Only a successful subscription starts the first state read. The battery read follows. While connected, a 30-second timer requests another battery reading. If a transaction is busy, one deferred poll is coalesced. Each command receives a new sequence. Write capacity, responses and confirmations have ten-second deadlines.

## What the controls show

The menu reads only confirmed noise state. Changing mode sends one of the three fixed EXP-003 values. A status-zero reply matching the command sequence advances the pending indicator. Only a subsequent item 17 notification carrying the requested three bytes completes the transition. Its sequence belongs to the earbuds. Unsolicited item 17 reports also update the displayed mode while idle or polling. Unsupported mode values clear the highlight. Timeouts, rejections and malformed responses produce visible feedback. The app never replays a mode change during recovery.

Battery bytes appear in hexadecimal wire order. The decoder retains each raw byte; EXP-002 can add verified interpretation independently of the transport.

## Connection lifetime

A lost connection clears battery, confirmed mode and in-flight commands. The session can make up to three automatic reconnect attempts, delayed by 2, 5 and 15 seconds. Each attempts a bounded scan for the previously selected peripheral. A manual Connect starts a new selection and retry budget. Sleep closes the BLE session; wake resumes discovery only if the owner had requested a connection. Radio unavailability suspends communication. The powered-on callback starts a fresh link. Callbacks from a replaced link cannot affect the new session. Disconnect and Quit cancel pending work. The app has no audio routing or playback controls.

Launch at login uses the native ServiceManagement main-app registration. Preferences reflects the system status and offers Login Items settings when approval is required. The Release artifact uses ad-hoc signing and is intended for local use. Publish reviewed source separately from build products, which can embed development paths. Distribution signing and notarization are outside this build.

## Hardware verification checklist — pending owner approval

- [ ] Install and launch the app. Inspect the headphones menu, light/dark appearances, Preferences, About and Quit. Confirm launch alone leaves the connection idle.
- [ ] Choose Connect and grant Bluetooth access if prompted. Check denial or powered-off feedback and verify recovery after restoring access.
- [ ] Select the intended earbuds. With multiple matches, check that the app waits for selection. Confirm the noise mode and three raw battery bytes populate after subscription.
- [ ] Keep the panel closed for at least a minute, then reopen it and verify battery polling using a local diagnostic trace if needed.
- [ ] From idle, perform ANC → Transparency → Normal twice. For each transition, observe the pending indicator, wait for confirmation, and record the audible result before the next action.
- [ ] Repeat a cycle with comfortable audio playback. Record whether playback continues. Compare with the previously verified CLI behavior.
- [ ] Change mode using the earbuds, where supported, and verify the menu reflects an unsolicited state report.
- [ ] Test loss of range, bounded reconnect, sleep/wake and manual Disconnect. Check that pending commands clear and no previous mode change is replayed.
- [ ] Install in a permanent Applications folder. Toggle launch at login, verify the system registration and test at the next login. Disable it again if desired.
