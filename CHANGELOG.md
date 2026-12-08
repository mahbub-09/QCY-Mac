# Changelog

## 0.1.0 · local release candidate

- Built a native SwiftUI menu bar app with explicit selection, BLE connection recovery, battery polling, noise controls, preferences and launch at login.
- Shared the CoreBluetooth transport and RCSP codec with the diagnostic CLI. Mode activation requires a matching status reply and a separate state report.
- Recorded hardware verification on one N20 Pro pair with firmware V2.2.11. The CLI read battery and current noise state and completed nine confirmed mode changes.
- Added offline tests for packet framing, command matching, pending state, disconnects, write capacity and bounded retries. The menu bar hardware checklist remains open.
