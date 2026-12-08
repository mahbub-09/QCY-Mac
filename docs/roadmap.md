# Roadmap

1. **Checkpoint 1 · reviewed.** The initial capture establishes the GATT service, RCSP framing and a repeatable battery query.
2. **Checkpoint 2 · verified on macOS.** Discovery, notification subscription and clean disconnection succeeded with the audio endpoint available.
3. **First macOS battery read · verified.** One item 2F query produced a sequence-matched response containing three raw bytes. See [the experiment record](experiments.md).
4. **Noise control · accepted as Checkpoint 4.** EXP-003 established three fixed settings. The Mac read the current state and completed two idle cycles and one playback cycle, with audible confirmation for every change.
5. **Native menu bar app v0.1.0.** Built and tested offline using the shared Bluetooth transport and codec. Next is approval to run the [app hardware checklist](architecture.md#hardware-verification-checklist--pending-owner-approval).

Source publication, a project license and any signed distribution release require separate maintainer decisions.
