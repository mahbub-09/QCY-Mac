# Changelog

## 0.2.1 · public source release

- Compacted the battery rows, highlighted confirmed controls in blue and added hover and press feedback to the Settings, Quit and About footer. The panel background now uses neutral frosted glass; verified nonzero battery levels at or below 20% display a red progress bar.
- Refined the menu panel to follow the supplied device/battery/noise-control/footer layout. Removed the visible battery timestamp and manual refresh control.
- Added automatic battery reads after connection and panel opening, every 30 seconds, and after reconnect/wake. Duplicate requests are suppressed or deferred behind the active transaction.
- Added native Liquid Glass surfaces on macOS 26+, with system-material fallback, Reduced Transparency and Reduced Motion support; kept the macOS 13 deployment target.
- Used the separate monochrome waveform SF Symbol for the menu bar. Restricted custom artwork remains local-only; the public target builds with the standard macOS application icon and includes a documented post-build local-icon helper.
- Kept verified Left/Right mapping, percentage progress bars for fresh nonzero values, raw-zero ambiguity, and no charging-case estimate.
- Added regression coverage for panel-open, periodic, duplicate, pending-command, reconnect and disconnected refresh behavior. All 31 offline tests pass. The arm64 Release app and debugging CLI build successfully; the source publication is available for build-from-source use.
- Final installation archived v0.2.0 locally, removed obsolete build/preview app bundles and refreshed registration. Hardware review caught and fixed an omitted device chooser. The installed private visual build connected, refreshed left/right battery values, confirmed all nine verified noise configurations with uninterrupted audio, restored scene memory and recovered after BLE disconnect/reconnect. Spotlight launch of 0.2.1, the private local app icon and monochrome waveform menu-bar icon were owner-confirmed; launch at login remains untested. The public target excludes the restricted ICNS and uses the standard macOS fallback icon.
- Final visual review accepted the neutral panel glass and single-corner rendering. The modern macOS path no longer adds a second rounded border over the native glass edge. The four-corner fix and low-battery red threshold are recorded in local Checkpoint 8; no new protocol or hardware writes were introduced.

## 0.2.0 · local development build

- Added typed support for the nine hardware-verified Normal, Transparency, Adaptive, Noisy and Commuting configurations.
- Added ANC scene buttons and neutral Level 1–3 controls to the menu bar panel. Adaptive has no intensity selector; Transparency has no extra controls.
- Preserved the last confirmed ANC scene and per-scene levels during the application session. Device state remains authoritative and unsupported reported tuples remain visible as unknown states.
- Kept the v0.1.0 installed app unchanged. GUI hardware acceptance for v0.2.0 is pending.

## 0.1.0 · local release candidate

- Built a native SwiftUI menu bar app with explicit selection, BLE connection recovery, battery polling, noise controls, preferences and launch at login.
- Shared the CoreBluetooth transport and RCSP codec with the diagnostic CLI. Mode activation requires a matching status reply and a separate state report.
- Recorded hardware verification on one N20 Pro pair with firmware V2.2.11. The CLI read battery and current noise state and completed nine confirmed mode changes.
- Added offline tests for packet framing, command matching, pending state, disconnects, write capacity and bounded retries. Owner-reported menu bar acceptance succeeded for the exercised checks; launch at login was skipped.
