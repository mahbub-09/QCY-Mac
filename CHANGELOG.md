# Changelog

## 0.2.1 · public source release

- Bundled the original QCY-Mac application artwork in the Xcode target and added the public-safe PNG to the README; Finder, Spotlight, the panel header and About panel now use the same build-integrated icon.
- Compacted the battery rows, highlighted confirmed controls in blue and added hover and press feedback to the Settings, Quit and About footer. The panel background now uses neutral frosted glass; verified nonzero battery levels at or below 20% display a red progress bar.
- Refined the menu panel to follow the supplied device/battery/noise-control/footer layout. Removed the visible battery timestamp and manual refresh control.
- Added automatic battery reads after connection and panel opening, every 30 seconds, and after reconnect/wake. Duplicate requests are suppressed or deferred behind the active transaction.
- Added native Liquid Glass surfaces on macOS 26+, with system-material fallback, Reduced Transparency and Reduced Motion support; kept the macOS 13 deployment target.
- Kept the separate monochrome waveform SF Symbol for the menu bar; it remains independent of the bundled application icon.
- Kept verified Left/Right mapping, percentage progress bars for fresh nonzero values, raw-zero ambiguity, and no charging-case estimate.
- Added regression coverage for panel-open, periodic, duplicate, pending-command, reconnect and disconnected refresh behavior. All 31 offline tests pass. The arm64 Release app and debugging CLI build successfully; the source publication is available for build-from-source use.
- Completed hardware acceptance for the nine verified noise configurations, scene memory, uninterrupted audio coexistence, BLE reconnect and appearance/error checks on the known N20 Pro pair. Launch at login remains untested. The public target now includes the original QCY-Mac artwork as a normal build resource.
- Finalized the neutral frosted-glass panel, single-corner rendering, blue confirmed-control styling and low-battery threshold without introducing new protocol writes.

## 0.2.0 · advanced noise control

- Added typed support for the nine hardware-verified Normal, Transparency, Adaptive, Noisy and Commuting configurations.
- Added ANC scene buttons and neutral Level 1–3 controls to the menu bar panel. Adaptive has no intensity selector; Transparency has no extra controls.
- Preserved the last confirmed ANC scene and per-scene levels during the application session. Device state remains authoritative and unsupported reported tuples remain visible as unknown states.
- Kept the supported command surface limited to the nine hardware-verified configurations and required device-authoritative confirmation.

## 0.1.0 · initial release

- Built a native SwiftUI menu bar app with explicit selection, BLE connection recovery, battery polling, noise controls, preferences and launch at login.
- Shared the CoreBluetooth transport and RCSP codec with the diagnostic CLI. Mode activation requires a matching status reply and a separate state report.
- Recorded hardware verification on one N20 Pro pair with firmware V2.2.11. The CLI read battery and current noise state and completed nine confirmed mode changes.
- Added offline tests for packet framing, command matching, pending state, disconnects, write capacity and bounded retries. Owner-reported menu bar acceptance succeeded for the exercised checks; launch at login was skipped.
