# Experiments

## EXP-001 · Initial offline review

Run from the repository root with the existing capture. These commands read a file. They do not open a Bluetooth interface.

```sh
capture=research/captures/qcy-initial.btsnoop
capinfos -c -u "$capture"
tshark -n -r "$capture" -q -z io,phs
tshark -n -r "$capture" -Y 'frame.number in {689,716,723,747}' -O btatt | rg 'UUID|Handle|Properties|Notification'
tshark -n -r "$capture" -Y 'frame.number in {1132,1147}' -T fields -e frame.number -e frame.time_relative -e btatt.handle -e btatt.value
tshark -n -r "$capture" -Y 'frame contains fe:dc:ba' -T fields -e frame.protocols | sort | uniq -c
tshark -n -r "$capture" -Y 'frame.protocols == "bluetooth:hci_h4:bthci_acl:btl2cap"' -T fields -e bthci_acl.chandle -e btl2cap.cmd_code | sort | uniq -c
```

The investigation also grouped ATT values by flag, verified declared lengths against value sizes and matched battery requests to replies by sequence. Git ignore rules were checked against both existing private inputs. See [protocol evidence](protocol.md) for results.

## Shared workflow for EXP-002 through EXP-004

Use the official Android QCY app. These are manual procedures for the owner after review. Keep the Mac discovery utility closed. Each run uses the same preparation, timestamp, collection and analysis steps below.

### Prepare and record phone time

1. Use the existing Bluetooth HCI snoop configuration that produced EXP-001. Check its status in Developer options before the run. If full capture is unavailable, stop and record that limitation. These procedures require neither root nor system-property changes. Android commonly stores snoop files under `/data/misc/bluetooth/logs`. [Android Bluetooth logging](https://source.android.com/docs/core/connect/bluetooth/verifying_debugging#debugging-with-logs)
2. In a Mac terminal open the project directory. Run the block below, changing the experiment name for subsequent runs. It creates a new private directory for every run. Keep this terminal open. Use the existing authorized ADB connection to the intended phone.
3. Record the app version, firmware, exact UI labels and starting settings in the action log. Pause media, keep other settings fixed and avoid unrelated Bluetooth activity. Open the earbuds' device page and allow 35 seconds of idle traffic. This gives one background battery poll for comparison.

```sh
# From the root of your checkout
umask 077
mkdir -p research/captures
run=$(mktemp -d "$PWD/research/captures/EXP-002.XXXXXX")
mark() {
    local stamp
    stamp=$(adb shell date +%s | tr -d '\r')
    case "$stamp" in (''|*[!0-9]*) echo 'Phone clock unavailable' >&2; return 1;; esac
    printf '%s\t%s\n' "$stamp" "$*" >> "$run/actions.tsv"
}
mark "start; official app version ___; firmware ___"
```

For every tap, type a `mark` command just before the action and another immediately after the visible result, for example `mark "before select ANC"` and `mark "after ANC displayed"`. Replace example labels and blanks with actual values. These are whole seconds on the phone clock. The interval between marks accounts for human reaction time. Leave ten seconds between changes. If two actions overlap or a tap opens a submenu, log each separately. Finish with `mark "end"`.

### Collect and extract after each run

- Prefer the current standalone BTSnoop file if the existing workflow exposes it. If the standard path is readable, run `adb pull /data/misc/bluetooth/logs/btsnoop_hci.log "$run/session.btsnoop"` once into the new directory. A vendor may use a different filename. If you already have a standalone capture, analyze that file directly.
- If app-level data is required and the non-root shell gets permission denied, use the established local fallback once after the run. Run `adb bugreport "$run/report.zip"`, then `python3 scripts/extract-snoop.py "$run/report.zip" "$run/extracted.btsnoop"`. The extractor reads only the chosen snoop member and refuses to overwrite a file. If it lists several snoop members, use `--member 'exact/listed/path'` and a fresh output name for each candidate. Check the time range to select the file covering your taps. One report can cover multiple experiments if their markers are distinct and the log still spans all of them. Keep the archive private. [Android bug report collection](https://developer.android.com/studio/debug/bug-report#adb)
- Set `capture="$run/session.btsnoop"` for a direct pull or `capture="$run/extracted.btsnoop"` for extraction. Verify with `capinfos -c -u "$capture"`. A stale, rotated, filtered or empty log may lack your action window or ATT values. Record the run as inconclusive if the necessary data is missing.

### Analyze each run offline

```sh
python3 scripts/analyze-capture.py "$capture" > "$run/timeline.tsv"
cat "$run/actions.tsv"
less -S "$run/timeline.tsv"
```

The timeline includes packet number, phone epoch seconds, seconds since capture start, connection handle, ATT operation, characteristic handle and decoded RCSP fields. Compare the **epoch** column with your marks. Use the startup discovery for that connection to check the service and value handles. In Wireshark, filter for `btatt.uuid16 == 0xa002` and inspect the subsequent characteristic declarations on that link. Compare against the EXP-001 discovery examples. If Android used cached services, use repeated matched battery exchanges to identify a candidate link and label the handle mapping provisional. Handles may change between sessions or be reused after reconnecting.

For byte comparisons, set `link` to the **link** value from the relevant rows (distinct from the characteristic handle). Run `python3 scripts/analyze-capture.py "$capture" --link "$link" --values > "$run/detail.tsv"`. Keep detail files private. Filter by the action interval and value handle. A write usually has ATT opcode 52 or 12, and a notification has 1B. Match direction, RCSP opcode, sequence and item where available. Record changed byte offsets, stable bytes, repeat trials and any replies. Exclude ordinary 2F battery polls when analyzing settings. The helper summarizes complete values in single ATT operations. Inspect fragments or other ATT operations in Wireshark if the timeline is incomplete. Share only sanitized frame references and pertinent bytes.

### EXP-002 · Identify the first two battery fields

- **Prepare.** Use one earbud until the official app can show a lower value for that side. Reconnect both earbuds to the phone. Keep the case state fixed.
- **Do.** Open the N20 Pro device page in QCY. Read the *labeled* left and right percentages. Run, for example, `mark "battery left=50 right=70 case=unavailable"`, substituting the actual readings. Leave the page open for 70 seconds, then mark both readings again. Repeat in a fresh run with the opposite side lower. If either reading changes, bracket the change with new marks.
- **Collect and compare.** Use the shared collection and timeline steps for each run. Locate at least two successful 2F query/reply pairs per stable window on the same link, opcode and sequence. Read `battery-raw` in the reply rows.
- **Success.** The first two bytes track the same labeled sides across both reversed inequalities. Retain both observations even if the order is opposite the upstream suggestion. Equal, stale or inconsistent readings leave the mapping open. Preserve byte three as unknown.

### EXP-003 · Normal, ANC and Transparency

- **Prepare.** On the QCY device page open the noise-control panel, note the original mode, select Normal (may be labeled Off) and mark the baseline. Leave scene and strength unchanged.
- **Do.** Starting in Normal, tap ANC → Transparency → Normal. Repeat this complete cycle a second time. Wait at least ten seconds after each confirmed change before the next tap. Bracket each tap with phone-time marks and record the mode actually displayed. Restore the original mode with a separate mark.
- **Collect and compare.** Extract the run and compare each marked transition with idle traffic. Group outgoing writes by destination mode and look for a paired reply or a device state notification. Compare both entries into each mode.
- **Success.** The same mode-specific field or sequence recurs on both trials, reverses on return and agrees with the displayed state. Record absent replies and incidental reads. Timing alone identifies a candidate.

### EXP-004 · ANC scenes and transparency adjustments

- **Device/UI.** QCY app 4.0.7 on the owner's N20 Pro, firmware V2.2.11 per the existing hardware record. The app exposed Normal, Transparency, and ANC scenes Adaptive, Noisy, Commuting. Adaptive displayed no bars; Noisy and Commuting each displayed three unlabeled bars; selecting either bar scene automatically chose B1. Transparency had no additional controls. This is owner-observed UI, not a general catalog claim.
- **Procedure.** The owner first confirmed Normal. M1 was exploratory and excluded because multiple settings had been tapped. M2 reset to Normal. M3–M32 then changed one named scene, mode, or bar at a time, with one whole-second phone epoch marker before each tap and owner confirmation of the displayed result. The sequence tested each ANC scene, all three Noisy and Commuting bars with reversals, Normal and Transparency transitions, and return to prior ANC scene/level. It ended in Normal. No settings were changed by ADB or by the Mac.
- **Capture and correlation.** HCI logging was reported enabled. The private bug-report archive was processed only by the existing snoop extractor; raw material remains ignored and local. TShark found the selected ATT link and complete item 17 frames. Capture epoch aligned to the phone markers with a +21,600 second offset for this run. The marked M3 action, for example, was followed by frame 2387 at 387.717 s elapsed; it wrote `01 05 00`, then frame 2410 at 388.683 s reported the same value. The offset is a run-specific timestamp correction, not a device property.
- **Scene and level observations.** Item 17's three data bytes tracked `mode, scene, level` for the tested controls. ANC scene codes were Adaptive `01 05 00`, Noisy `01 01 00`, and Commuting `01 02 00`. The Noisy bars mapped B1/B2/B3 to third-byte `00/01/02` while scene byte stayed `01` (example frames 3055, 3167, 3308). Commuting bars mapped the same three values while scene byte stayed `02` (frames 3830, 3959, 4023). Reversals reproduced prior tuples. This independently varies scene and level for Noisy and Commuting. Adaptive had no displayed level control and was observed at `01 05 00`; its other possible level values were not tested. Transparency remained the previously verified fixed tuple `03 01 04` and exposed no intensity/scene controls.
- **Persistence and other items.** After setting Commuting B2, Normal then Commuting restored B2 (frames 4507, 4544, 4652). Transparency then Commuting also restored B2 (4817, 4883). Noisy B2 similarly returned after Normal and Transparency (5401, 5423, 5461, 5662, 5780). Across this selected link, all 40 observed item 17 writes had a matching status-00 sequence ACK and a subsequent matching item 17 state notification. The phone's settings traffic used item 17; the same capture also contains background item reads (including battery item 2F) and unrelated notifications. No additional setting write was identified in the controlled sequence.
- **Limits.** These are packet observations from one pair and owner-reported UI labels/readback. They establish the app-exposed scenes and bar mapping on this unit, not acoustic attenuation levels, scene semantics beyond their labels, adaptive algorithm behavior, or unsupported values. There is no Transparency intensity control to probe in app 4.0.7. M1 and pre-M3 traffic are not used to infer controlled results. Raw reports and detailed packet values remain private.

### EXP-005 · macOS advanced ANC verification · paused after shutdown event

- **Preparation.** The owner closed the Android QCY app, disconnected the earbuds from Android, quit installed QCY-Mac v0.1.0, verified normal Mac audio playback, then disconnected the earbuds from Mac audio while leaving Bluetooth on. A sandboxed CLI attempt was denied before scanning; running the same CLI outside the sandbox received Bluetooth authorization. The first authorized scan during Mac audio pairing found no model advertisement. After audio disconnect, the scan matched the N20 Pro product advertisement. CLI selection was explicit; A002/0001 was Write Without Response and A002/0002 Notify. No competing QCY control session was active.
- **Read-only starting state.** The initial item 17 query used sequence `57`, frame `FE DC BA C0 FF 00 04 57 FE 01 17 EF`; response `FE DC BA 00 FF 00 07 00 57 17 03 02 00 00 EF` reported Normal in 57.8 ms.
- **Eight completed writes.** For every write below, the CLI received `FE DC BA 00 FF 00 02 00 <sequence> EF` (status 00), then an independent state frame `FE DC BA 80 FF 00 06 <device-sequence> 17 03 <value bytes> EF` with exactly the requested tuple. ACK and state times are measured from write submission. These are CLI/CoreBluetooth observations; audio reports are owner observations.

| Requested configuration | Previous reported configuration | TX frame | ACK ms | State report (`80`, device seq, tuple) | State ms | State result | Owner audio report |
|---|---|---|---:|---|---:|---|---|
| Adaptive | Normal | `FE DC BA C0 FF 00 06 58 17 03 01 05 00 EF` | 61.5 | `0E · 01 05 00` | 961.3 | Match | ANC difference audible vs Normal |
| Noisy 1 | Adaptive | `FE DC BA C0 FF 00 06 59 17 03 01 01 00 EF` | 44.8 | `0F · 01 01 00` | 1394.7 | Match | Different noise-control character vs Adaptive |
| Noisy 2 | Noisy 1 | `FE DC BA C0 FF 00 06 5A 17 03 01 01 01 EF` | 72.8 | `10 · 01 01 01` | 882.6 | Match | Audible difference from Noisy 1 |
| Noisy 3 | Noisy 2 | `FE DC BA C0 FF 00 06 5B 17 03 01 01 02 EF` | 51.4 | `11 · 01 01 02` | 1401.3 | Match | Audible difference from Noisy 2 |
| Noisy 2, downward | Noisy 3 | `FE DC BA C0 FF 00 06 5C 17 03 01 01 01 EF` | 58.0 | `12 · 01 01 01` | 1408.8 | Match | Change from level 3 was audible as expected |
| Noisy 1, downward | Noisy 2 | `FE DC BA C0 FF 00 06 5D 17 03 01 01 00 EF` | 60.9 | `13 · 01 01 00` | 1411.0 | Match | Change from level 2 was audible as expected |
| Commuting 1 | Noisy 1 | `FE DC BA C0 FF 00 06 5E 17 03 01 02 00 EF` | 43.9 | `14 · 01 02 00` | 1392.9 | Match | Different ANC scene audible |
| Commuting 2 | Commuting 1 | `FE DC BA C0 FF 00 06 5F 17 03 01 02 01 EF` | 57.8 | `15 · 01 02 01` | 897.8 | Match | Not separately reported before stopping |

- **Latency summary.** Across eight successful setting writes, ACK latency was 43.9–72.8 ms (mean 56.4 ms); matching state notification latency was 882.6–1411.0 ms (mean 1218.8 ms). There were no observed rejections, sequence mismatches, state mismatches, or setting timeouts in these eight writes.
- **Stop event and reconnect read.** Immediately after the Commuting 2 confirmation, the CLI link disconnected. The owner reports hearing an actual shutdown voice prompt and manually powering the earbuds back on; they then automatically reconnected to the Mac audio endpoint. A subsequent CLI reconnection and read returned `01 02 01` (Commuting 2) in 55.4 ms: request `FE DC BA C0 FF 00 04 31 FE 01 17 EF`, response `FE DC BA 00 FF 00 07 00 31 17 03 01 02 01 EF`. Whether that read occurred before or after the owner's manual power-on was not established. Thus it demonstrates a readback after the link interruption but does not yet establish setting persistence across a confirmed power cycle. The relationship between the setting command, shutdown prompt and link loss is unknown. No further settings were transmitted after this event.
- **Status and limitations.** EXP-005 is paused before Commuting 3, Commuting downward transitions, Normal/Transparency switching, scene-level persistence cycles, playback changes, and a planned controlled reconnect. The initial audio playback check was owner-confirmed, but no advanced command was tested during playback. Restore Normal and full test completion remain outstanding. Do not infer that item 17 caused or did not cause the shutdown; investigate before resuming. Raw identifiers and local captures remain private.

### EXP-005 shutdown investigation · decision gate

**Preservation and evidence boundary.** The typed model, CLI, tests and partial results remain uncommitted above `a6057f2`; Checkpoint 5 and the installed v0.1.0 app are preserved. The available incident evidence is the recorded CLI transcript and owner reports. No standalone EXP-005 HCI capture or timestamped full session log was found under the research capture directory. The Android bug reports remain unopened. The owner now confirms that the shutdown prompt occurred in both earbuds.

**Command audit.** Commuting 2 TX was `FE DC BA C0 FF 00 06 5F 17 03 01 02 01 EF` (14 bytes total; declared parameter count 6 = sequence, item, item length, three data bytes). Android EXP-004 frame 3959 at 863.995 s sent `FE DC BA C0 FF 00 06 62 17 03 01 02 01 EF`. They differ only in transaction sequence. ACK status 00 echoed sequence 5F; the independent state report used device sequence 15 and tuple `01 02 01`. All eight logged setting frames have valid lengths, opcode FF and observed item 17 tuples, with fresh sequences 58–5F. No malformed or unintended command was identified. There is no macOS HCI record to independently exclude unlogged traffic at the controller.

**Control flow audit.** The CLI sends only while `waitingToWrite`, changes phase immediately after successful submission, and has no automatic setting retry or setting polling. Notifications do not generate writes. ACKs are matched by opcode/sequence; full tuple equality is required after ACK for confirmation. Duplicate writable callbacks cannot repeat a successfully submitted request. A failed capacity check does not transmit. The shared transport has one `writeValue` call and one `cancelPeripheralConnection` call. Cancellation follows explicit finish, signal, failure or timeout; successful state confirmation only opens the next prompt. The old observed disconnect path printed `Disconnected` and exited with code 1 directly; no preceding finish/cancel message appears. The old transport discarded the disconnection error, so the original reason cannot be recovered from that transcript. Current code retains error domain/code and records local cancellation and monotonic session/BLE elapsed time. Process exit does release its local BLE client, but no evidence shows that process exit initiated the earbud shutdown.

**Missing timing and battery evidence.** The original transcript places the disconnect after confirmation, but does not timestamp that gap; the earlier description “immediately” is not a measured interval. Commands were serialized and separated by owner questions/replies, rather than burst together. Exact inter-command intervals, total BLE-only duration and total time since Mac audio disconnect were not timestamped; they cannot be calculated reliably from the recorded per-command latencies. There was no battery read during the affected session. Earlier Android battery values are from another session and do not establish battery at shutdown. Both earbuds shutting down is owner-reported; CoreBluetooth observed one control peripheral disconnect, not two separately measured earbud links.

**Read-only hardware follow-up.** The owner confirmed both earbuds powered on, ordinary audio playing through both, Android disconnected and QCY-Mac quit. No noise setting writes were sent. A new `inspect` CLI path permits only the previously verified item 2F battery query, item 17 current-state query, CoreBluetooth retrieval and passive observation. Read queries use ATT writes, but do not set noise or other settings.

| Observation | Verified result |
|---|---|
| Initial discovery with audio connected | Fresh manufacturer model match available; selected N20 Pro, A002/0001 Write Without Response and A002/0002 Notify |
| Battery at BLE +0.2 s | TX `FE DC BA C0 FF 00 04 88 FE 01 2F EF`; RX `FE DC BA 00 FF 00 07 00 88 2F 03 64 64 00 EF` |
| Current state at BLE +16.5 s | Sequence 41 query returned `01 02 01` in 53.9 ms |
| Passive interval | 60 seconds without application writes; notifications arrived; no disconnect callback |
| Battery at BLE +105.5 s | Sequence 8D query returned `64 64 00` again |
| First session close | Explicit local cancellation at BLE 114.9 s / process 135.6 s; disconnect confirmed |
| Second session | Reconnected while audio stayed connected; battery sequence E4 returned `64 64 00` |
| Retrieval at BLE +19.5 s | `retrieveConnectedPeripherals(withServices: [A002])` returned 1; `retrievePeripherals(withIdentifiers:)` matched the selected identifier once; no identifiers logged |
| Second current-state read | Sequence A5 returned `01 02 01` in 33.4 ms |
| Second close | Explicit local cancellation at BLE 43.8 s / process 66.9 s; disconnect confirmed |
| Audio / shutdown | Owner confirmed normal playback in both ears throughout and no shutdown prompt |

Raw battery fields were decimal `100, 100, 0`; side labels and the third field remain unverified. These new readings cannot establish the battery at the original shutdown. Both current-state reads preserve the prior Commuting 2 tuple; no further setting was sent to establish it. Fresh advertisements supplied both selections, so retrieval without advertisements and reconnection using only a saved identifier are not hardware-verified. The shared transport now provides retrieval and an identifier fallback on connect; identifiers remain in memory only, so a fresh process has no persisted selected identity. Existing app reconnection still scans before selecting its remembered target.

**Hypotheses and decision.** Automatic power-off associated with losing the ordinary audio connection is plausible, but the timer, enabled setting and applicability to BLE-only sessions are unknown. A firmware fault, battery issue or other shutdown trigger has not been excluded. Upstream PairFree lists timed power-off for the N20 Pro but explicitly marks the model untested; this is external interpretation, not verification on this pair ([catalog](https://github.com/Omega-Destroyer/PairFree/blob/main/docs/devices/qcy.md)). No automatic-off setting was read or changed, and no BLE-only shutdown was deliberately reproduced. The short successful audio-plus-BLE observation establishes coexistence for this run, not a long-duration stability guarantee.

Resume only after explicit owner approval: retain ordinary Mac audio and playback, use a single CLI client, log monotonic connection and action times plus exact TX/RX values and disconnect reasons, read battery/state before starting, perform one documented change at a time and repeat reads after reconnection. Keep the remaining matrix small and stop on any shutdown, mismatch or repeated timeout. End with Normal after the approved setting sequence. At this decision gate the device was left at its reported Commuting 2 setting, audio connected; Normal restoration remains outstanding because all setting writes are gated.


## First macOS BLE discovery

The Mac reported Bluetooth authorization allowed and the adapter powered on. Its audio inventory listed QCY MeloBuds N20 Pro as the default Bluetooth output before the scan. This measures audio endpoint availability. Playback continuity requires a listening observation.

The first ten-second scan listed eight peripherals and produced no name or A002 advertisement match. It ended at the device-selection prompt. A check of EXP-001 frame 186 confirmed the manufacturer data prefix `1C 52 80 79`. The utility now recognizes that prefix, which combines the company field with the N20 Pro product ID. It identifies a model and could match more than one physical pair.

After rebuilding, the second scan listed eight peripherals. One unnamed entry matched the model prefix. The utility reached the explicit selection prompt. The build succeeded and all four offline codec tests passed.

The owner selected the matching entry. CoreBluetooth connected and discovered service A002. Characteristic 0001 reported property mask 0x0004 (Write Without Response), and characteristic 0002 reported 0x0010 (Notify). After separate owner confirmation, CoreBluetooth acknowledged the subscription with `isNotifying == true`. Zero notification callbacks arrived in the ten-second idle window. The utility requested cancellation, received the disconnect callback and exited with status 0. The discovery target has no application write call.

A read-only audio inventory sampled roughly every two seconds across the successful scan, BLE connection, subscription and disconnection. Every sample showed the QCY Bluetooth audio endpoints present with QCY selected as the default output, including after BLE disconnection. Audible playback and events between samples were unmeasured. The Android phone's connection state was not independently checked.

For a repeat, run `.build/debug/qcy-discovery scan` and use the number shown for that run. If prompted, choose Allow for Bluetooth. The permission can be reviewed under System Settings → Privacy & Security → Bluetooth. [Apple privacy settings](https://support.apple.com/guide/mac-help/mchl211c911f/mac)

The next connectivity milestone is a separately approved single battery query after subscription, checking for a matching response while monitoring audio. EXP-002 remains the experiment for assigning left/right labels.

## First live macOS battery query

Checkpoint 2 preserves the discovery-only implementation. For the battery run, the owner selected the single matching N20 Pro candidate. The Mac discovered A002 with Write Without Response on 0001 and Notify on 0002. CoreBluetooth confirmed subscription before the CLI submitted one write.

| Direction | ATT characteristic | Complete RCSP frame |
| --- | --- | --- |
| Mac → earbuds | A002/0001 | `FE DC BA C0 FF 00 04 35 FE 01 2F EF` |
| Earbuds → Mac | A002/0002 | `FE DC BA 00 FF 00 07 00 35 2F 03 46 46 00 EF` |

The response passed validation for framing, seven parameter bytes, response flag 00, opcode FF, status 00, sequence 35, item 2F and item length 03. Its raw fields were **46 46 00** hex, or **70, 70, 0** decimal. The transaction used a fresh one-byte sequence in place of the example capture's 71. No startup application commands or retries were needed in this session.

CoreBluetooth confirmed disconnection and the program exited with status 0. Before the scan and after disconnection, macOS reported the QCY Bluetooth audio endpoints present and the earbuds selected as default output. These two observations establish availability at both checks. Continuous playback was not measured.

The build succeeded and five offline XCTest cases passed, including matching a generated transaction to its reply after unrelated or malformed input. The official app was not used to cross-check this live reading. EXP-002 remains necessary to assign sides, and the third field remains unknown.

## EXP-003 results

The tester confirmed full HCI logging on the Android phone and verified the highlighted mode in the official QCY app after each tap. The app initially showed ANC. After establishing Normal, we held an idle baseline for over 35 seconds. Each subsequent transition began at least ten seconds after the preceding confirmation. Both complete cycles ended in Normal. Confirmation refers to the app display. No independent acoustic measurements were taken.

Non-root ADB could not read the standard snoop path. We collected one local bug report and extracted only the latest snoop member to a new file. It contains 5,262 packets over 624.482325 seconds. Discovery frames 725, 768 and 774 establish A002, the 0006/0008 value handles and the notification descriptor. We used the existing analyzer on this connection, compared complete writes and notifications inside each action window, and excluded the recurring 2F battery exchanges.

Phone action windows were aligned to the capture clock before matching writes. Each of the seven windows contained one item 17 setting write. The table retains capture-relative elapsed time and original packet numbers for comparison.

| Confirmed action | Capture write time (seconds from start) | App write · frame and complete RCSP packet | Decoded sequence / mode value | Earbud ACK · frame and complete packet | Earbud state · frame and complete packet | Confidence |
|---|---:|---|---|---|---|---|
| Baseline ANC → Normal | 142.853667 | 2251 · `FE DC BA C0 FF 00 06 BD 17 03 02 00 00 EF` | BD / 02 00 00 | 2266 · `FE DC BA 00 FF 00 02 00 BD EF` | 2267 · `FE DC BA 80 FF 00 06 33 17 03 02 00 00 EF` | High |
| 1 · Normal → ANC | 212.670501 | 2711 · `FE DC BA C0 FF 00 06 C1 17 03 01 05 00 EF` | C1 / 01 05 00 | 2725 · `FE DC BA 00 FF 00 02 00 C1 EF` | 2731 · `FE DC BA 80 FF 00 06 34 17 03 01 05 00 EF` | High |
| 1 · ANC → Transparency | 295.185636 | 3183 · `FE DC BA C0 FF 00 06 C8 17 03 03 01 04 EF` | C8 / 03 01 04 | 3198 · `FE DC BA 00 FF 00 02 00 C8 EF` | 3200 · `FE DC BA 80 FF 00 06 35 17 03 03 01 04 EF` | High |
| 1 · Transparency → Normal | 344.823365 | 3487 · `FE DC BA C0 FF 00 06 CB 17 03 02 00 00 EF` | CB / 02 00 00 | 3502 · `FE DC BA 00 FF 00 02 00 CB EF` | 3517 · `FE DC BA 80 FF 00 06 36 17 03 02 00 00 EF` | High |
| 2 · Normal → ANC | 392.634640 | 3785 · `FE DC BA C0 FF 00 06 CE 17 03 01 05 00 EF` | CE / 01 05 00 | 3796 · `FE DC BA 00 FF 00 02 00 CE EF` | 3805 · `FE DC BA 80 FF 00 06 37 17 03 01 05 00 EF` | High |
| 2 · ANC → Transparency | 443.202413 | 4204 · `FE DC BA C0 FF 00 06 D3 17 03 03 01 04 EF` | D3 / 03 01 04 | 4219 · `FE DC BA 00 FF 00 02 00 D3 EF` | 4220 · `FE DC BA 80 FF 00 06 38 17 03 03 01 04 EF` | High |
| 2 · Transparency → Normal | 481.767140 | 4431 · `FE DC BA C0 FF 00 06 D6 17 03 02 00 00 EF` | D6 / 02 00 00 | 4440 · `FE DC BA 00 FF 00 02 00 D6 EF` | 4441 · `FE DC BA 80 FF 00 06 39 17 03 02 00 00 EF` | High |

The seven ACKs arrived 48–68 ms after their writes. The distinct state notifications arrived 434–993 ms after the writes. Each state packet carried the same three value bytes as its corresponding write. Earlier item 17 traffic outside the action windows is excluded from the mapping. Additional reads of item 32 followed both ANC selections (2727/2729 and 3797/3799). Item 14 also appeared in periodic reads across different modes. Neither read establishes a prerequisite for switching.

The owner-confirmed transitions and repeated packets give high confidence for these three values on this pair and firmware. See [protocol interpretation](protocol.md#noise-control-on-the-n20-pro). No noise command was sent from macOS.

## Live macOS noise-control verification

The owner selected the N20 Pro advertising product ID 8079. The CLI confirmed A002/0001 supported Write Without Response and A002/0002 supported Notify, then subscribed. EXP-003 frames 833 and 839 verified the initial state-read request and response. The Mac sent one command per selection and waited for a separate observation from the listener before proceeding.

The initial read sent `FE DC BA C0 FF 00 04 69 FE 01 17 EF` and received `FE DC BA 00 FF 00 07 00 69 17 03 02 00 00 EF` after 54.7 ms. It reported normal [02 00 00]. All times below measure elapsed time from submission of the write to the CoreBluetooth callback using a monotonic clock.

| Trial | Request / device sequence (hex) | Complete TX on 0001 | Complete ACK on 0002 (latency) | Complete state report on 0002 (latency) | Listener observation |
|---|---|---|---|---|---|
| Idle 1 · ANC | 6A / 3C | `FE DC BA C0 FF 00 06 6A 17 03 01 05 00 EF` | `FE DC BA 00 FF 00 02 00 6A EF` (23.9 ms) | `FE DC BA 80 FF 00 06 3C 17 03 01 05 00 EF` (997.8 ms) | ANC audible, playback paused |
| Idle 1 · Transparency | 6B / 3D | `FE DC BA C0 FF 00 06 6B 17 03 03 01 04 EF` | `FE DC BA 00 FF 00 02 00 6B EF` (25.4 ms) | `FE DC BA 80 FF 00 06 3D 17 03 03 01 04 EF` (417.6 ms) | Transparency audible, playback paused |
| Idle 1 · Normal | 6C / 3E | `FE DC BA C0 FF 00 06 6C 17 03 02 00 00 EF` | `FE DC BA 00 FF 00 02 00 6C EF` (35.4 ms) | `FE DC BA 80 FF 00 06 3E 17 03 02 00 00 EF` (991.7 ms) | Normal audible, playback paused |
| Idle 2 · ANC | 6D / 3F | `FE DC BA C0 FF 00 06 6D 17 03 01 05 00 EF` | `FE DC BA 00 FF 00 02 00 6D EF` (30.4 ms) | `FE DC BA 80 FF 00 06 3F 17 03 01 05 00 EF` (949.5 ms) | ANC audible, playback paused |
| Idle 2 · Transparency | 6E / 40 | `FE DC BA C0 FF 00 06 6E 17 03 03 01 04 EF` | `FE DC BA 00 FF 00 02 00 6E EF` (33.3 ms) | `FE DC BA 80 FF 00 06 40 17 03 03 01 04 EF` (1046.8 ms) | Transparency audible, playback paused |
| Idle 2 · Normal | 6F / 41 | `FE DC BA C0 FF 00 06 6F 17 03 02 00 00 EF` | `FE DC BA 00 FF 00 02 00 6F EF` (25.2 ms) | `FE DC BA 80 FF 00 06 41 17 03 02 00 00 EF` (998.3 ms) | Normal audible, playback paused |
| Playback · ANC | 70 / 44 | `FE DC BA C0 FF 00 06 70 17 03 01 05 00 EF` | `FE DC BA 00 FF 00 02 00 70 EF` (33.4 ms) | `FE DC BA 80 FF 00 06 44 17 03 01 05 00 EF` (426.8 ms) | ANC audible, playback uninterrupted |
| Playback · Transparency | 71 / 45 | `FE DC BA C0 FF 00 06 71 17 03 03 01 04 EF` | `FE DC BA 00 FF 00 02 00 71 EF` (37.2 ms) | `FE DC BA 80 FF 00 06 45 17 03 03 01 04 EF` (430.4 ms) | Transparency audible, playback uninterrupted |
| Playback · Normal | 72 / 46 | `FE DC BA C0 FF 00 06 72 17 03 02 00 00 EF` | `FE DC BA 00 FF 00 02 00 72 EF` (35.0 ms) | `FE DC BA 80 FF 00 06 46 17 03 02 00 00 EF` (429.5 ms) | Normal audible, playback uninterrupted |

The two idle cycles and one separate playback cycle all succeeded on this pair with firmware V2.2.11. The owner started a track on the Mac at a comfortable volume before the playback cycle. Playback continuity is a listener report. No acoustic instrumentation was used. All nine ACKs matched the request sequence and each subsequent state report carried the requested three bytes. No rejections, timeouts or retransmissions occurred. The last confirmed mode was Normal. CoreBluetooth confirmed disconnection and the process exited with status 0.

The full Swift build and all eight unit tests passed before the live session. The tests cover captured encodings, successful and rejected responses, malformed and unrelated frames, sequence matching and the separate state-confirmation requirement. Scene and level variation remain untested on macOS.

## Resume build and local installation · 2026-12-09

Starting state was the original development repository at Checkpoint 4 (`86c3428`) with uncommitted v0.1.0 source and documentation changes. Those changes and ignored research directories were preserved. No second publication checkout or configured Git remote was found in the available Developer directory; its current state was not inspected.

The SwiftPM diagnostic CLI built successfully. The complete offline suite passed all 14 tests (8 RCSP codec/transaction tests and 6 session/mock-transport tests). Xcode Release build succeeded for arm64 on macOS 27.2.1. Bundle checks reported `org.qcymac.companion`, version `0.1.0`, the Bluetooth usage description, an arm64 Mach-O executable and a valid ad-hoc local signature. The app was copied to the user's Applications folder, and the launch request returned successfully. No binary was published.

The menu-bar UI was not accessible through the available desktop automation, so subsequent GUI evidence came from the owner's direct observations. The interactive acceptance record is in [the architecture checklist](architecture.md#gui-and-hardware-acceptance-checklist).

## Owner-reported app acceptance · 2026-12-09

During the interactive checklist, the owner confirmed the menu bar icon and disconnected panel, then reported successful Bluetooth authorization, N20 Pro discovery/selection/connection, mode and battery display, two mode cycles, uninterrupted audio during switching, raw battery bytes after a closed-panel interval, charging-case disconnection/reconnection with the previous mode restored, Bluetooth off/on recovery, sleep/wake recovery, quit/relaunch, Light/Dark appearance and error handling. The app was back in Normal mode. Launch at login was skipped at the owner's request. These are owner reports from one pair; no app-side packet trace, screenshot record or independent acoustic measurement was collected. See [the checklist](architecture.md#gui-and-hardware-acceptance-checklist) for per-item evidence labels.

### EXP-005 resumed with ordinary audio connected

The owner reports that the N20 Pro automatically powers off after five minutes without a normal Bluetooth connection. The original experiment disconnected ordinary Mac audio while retaining BLE control. This is now the leading explanation for the shutdown; neither the original interval nor the timer trigger was independently measured. BLE control connectivity alone must not be treated as ordinary Bluetooth audio connectivity. The owner authorized the nine documented configurations again and confirmed both earbuds playing continuously, Android disconnected and QCY-Mac quit.

The resumed CLI session uses the shared transport, includes CoreBluetooth retrieval without disconnecting audio, and stores its transcript only under ignored research paths. One request was in flight at a time. Battery and current-state queries remain read-only in purpose even though they use ATT writes. Full per-command observations follow below.

All 11 resumed setting writes received status-00 ACKs and independent matching state reports (11/11 each). ACK min/mean/max 41.0/51.4/92.5 ms; state min/mean/max 431.1/758.1/1398.6 ms. No rejection, state mismatch, setting timeout, unexpected disconnect or shutdown occurred. Across original and resumed tests, 19/19 writes received success ACKs and matching reports; the original shutdown is a separate lifecycle incident.

| Requested / previous | Timing | Exact TX | ACK frame / latency | Independent state frame / latency | Owner observation |
|---|---|---|---|---|---|
| ANC Commuting level 3 / ANC Commuting level 2 [01 02 01] | session 37.5 s; BLE 15.2 s | `FE DC BA C0 FF 00 06 63 17 03 01 02 02 EF` | `FE DC BA 00 FF 00 02 00 63 EF` / 48.5 ms | `FE DC BA 80 FF 00 06 09 17 03 01 02 02 EF` / 1398.6 ms | Audible change; playback uninterrupted |
| ANC Commuting level 2 / ANC Commuting level 3 [01 02 02] | session 73.1 s; BLE 50.8 s | `FE DC BA C0 FF 00 06 64 17 03 01 02 01 EF` | `FE DC BA 00 FF 00 02 00 64 EF` / 47.5 ms | `FE DC BA 80 FF 00 06 0C 17 03 01 02 01 EF` / 857.5 ms | Audible change; playback uninterrupted |
| ANC Commuting level 1 / ANC Commuting level 2 [01 02 01] | session 87.3 s; BLE 65.1 s | `FE DC BA C0 FF 00 06 65 17 03 01 02 00 EF` | `FE DC BA 00 FF 00 02 00 65 EF` / 44.5 ms | `FE DC BA 80 FF 00 06 0D 17 03 01 02 00 EF` / 854.7 ms | Audible change; playback uninterrupted |
| ANC Adaptive / ANC Commuting level 1 [01 02 00] | session 101.7 s; BLE 79.4 s | `FE DC BA C0 FF 00 06 66 17 03 01 05 00 EF` | `FE DC BA 00 FF 00 02 00 66 EF` / 52.4 ms | `FE DC BA 80 FF 00 06 0E 17 03 01 05 00 EF` / 443.5 ms | Audible change; playback uninterrupted |
| ANC Noisy level 2 / ANC Adaptive [01 05 00] | session 117.2 s; BLE 95.0 s | `FE DC BA C0 FF 00 06 67 17 03 01 01 01 EF` | `FE DC BA 00 FF 00 02 00 67 EF` / 92.5 ms | `FE DC BA 80 FF 00 06 11 17 03 01 01 01 EF` / 901.8 ms | Audible change; playback uninterrupted |
| Normal / ANC Noisy level 2 [01 01 01] | session 132.2 s; BLE 109.9 s | `FE DC BA C0 FF 00 06 68 17 03 02 00 00 EF` | `FE DC BA 00 FF 00 02 00 68 EF` / 41.0 ms | `FE DC BA 80 FF 00 06 09 17 03 02 00 00 EF` / 431.1 ms | Audible change; playback uninterrupted |
| Transparency / Normal [02 00 00] | session 152.0 s; BLE 129.7 s | `FE DC BA C0 FF 00 06 6A 17 03 03 01 04 EF` | `FE DC BA 00 FF 00 02 00 6A EF` / 47.0 ms | `FE DC BA 80 FF 00 06 0A 17 03 03 01 04 EF` / 439.4 ms | Audible change; playback uninterrupted |
| ANC Commuting level 2 / Transparency [03 01 04] | session 163.3 s; BLE 141.0 s | `FE DC BA C0 FF 00 06 6B 17 03 01 02 01 EF` | `FE DC BA 00 FF 00 02 00 6B EF` / 43.7 ms | `FE DC BA 80 FF 00 06 0B 17 03 01 02 01 EF` / 853.9 ms | Audible change; playback uninterrupted |
| ANC Noisy level 1 / ANC Commuting level 2 [01 02 01] | session 177.7 s; BLE 155.4 s | `FE DC BA C0 FF 00 06 6C 17 03 01 01 00 EF` | `FE DC BA 00 FF 00 02 00 6C EF` / 49.9 ms | `FE DC BA 80 FF 00 06 0C 17 03 01 01 00 EF` / 860.0 ms | Audible change; playback uninterrupted |
| ANC Noisy level 3 / ANC Noisy level 1 [01 01 00] | session 189.9 s; BLE 167.6 s | `FE DC BA C0 FF 00 06 6D 17 03 01 01 02 EF` | `FE DC BA 00 FF 00 02 00 6D EF` / 44.0 ms | `FE DC BA 80 FF 00 06 0D 17 03 01 01 02 EF` / 854.1 ms | Audible change; playback uninterrupted |
| Normal / ANC Noisy level 3 [01 01 02] | session 31.5 s; BLE 8.9 s | `FE DC BA C0 FF 00 06 48 17 03 02 00 00 EF` | `FE DC BA 00 FF 00 02 00 48 EF` / 54.3 ms | `FE DC BA 80 FF 00 06 10 17 03 02 00 00 EF` / 444.6 ms | Audible change; playback uninterrupted |

The initial state was Commuting 2 (read latency 59.5 ms). Battery reads at BLE +9.5 s and +251.9 s returned `64 64 00` (decimal raw `100,100,0`). At +318.4 s, the current-state query returned Noisy 3 (`01 01 02`) in 58.4 ms. Local BLE cancellation and confirmed disconnection occurred at +321.6 s, exceeding five minutes with ordinary audio continuously connected. A fresh CLI session reconnected without disconnecting audio; its initial query returned Noisy 3 unchanged in 89.6 ms. The owner confirmed uninterrupted playback in both ears throughout, and no shutdown prompt. This verifies scene and level persistence across BLE disconnection/reconnection. Fresh model advertisements supplied both selections; identifier-only reconnection without advertisements remains untested.

Normal/Transparency/ANC transitions and explicit restoration of full tuples succeeded. Because outgoing settings include the entire tuple, returning to a requested scene/level cannot independently establish hidden per-scene memory. The Android EXP-004 evidence remains the basis for automatic app restoration after mode switches; no partial or undocumented command was introduced. Final Normal restoration (sequence 48) received success ACK and matching state, and the owner confirmed ANC off with uninterrupted playback. Final battery stayed `64 64 00`; the second session closed normally at BLE +26.0 s. Side labels and battery field three remain unknown. No unrelated setting changes were reported; unrelated notifications were ignored.

The original 20 offline tests passed (12 RCSP, 8 session), and one additional session-memory regression test now brings the current total to 21. The CLI built, and the Release application built in temporary DerivedData without replacing the installed v0.1.0 app. Existing mock tests do not model OS peripheral retrieval; platform retrieval outcomes and limits are recorded as hardware evidence. This result covers one pair on recorded firmware V2.2.11 and a short playback test, not long-duration reliability, power-cycle persistence or acoustic calibration. The five-minute no-normal-connection power-off is owner-reported and remains the leading, unmeasured explanation of the original incident. All v0.2 GUI changes remain uncommitted for review and were not hardware-tested.

The subsequent v0.2.The owner reports all nine GUI configurations working, Noisy and Commuting downward transitions, session memory, Transparency round-trip, uninterrupted playback, menu close/reopen, charging-case recovery, Bluetooth off/on, quit/relaunch and sleep/wake recovery. Normal was restored. Launch at login and identifier-only reconnection without advertisements were not tested. These results are owner observations; no acoustic measurements are claimed.


### EXP-002 · Battery field mapping resumed

The Android app initially showed both earbuds at 60%. The owner used only the left earbud during the marked interval while the other side was unavailable. At the subsequent check, the QCY app showed Left 50%, Right 70%, and no case reading. The captured item 2F stream repeatedly returned `50,70,0` after both buds were available; before that, the stream included `60,0,0` then `50,0,0`, and an earbud-originated item 2F report showed `50,70,0`. The labeled app and packet values matched. No separate Case reading was available, so byte three zero remains unknown.

With both earbuds connected to Mac audio, the CLI `inspect` workflow retrieved the N20 Pro peripheral without an advertisement, subscribed and sent one verified item 2F read: request sequence `61`, `FE DC BA C0 FF 00 04 61 FE 01 2F EF`; response `FE DC BA 00 FF 00 07 00 61 2F 03 32 46 00 EF` (`50,70,0`). The owner confirmed audio remained uninterrupted. This first unequal comparison agrees with the QCY app's Left 50% / Right 70% display.

For the reverse comparison, the owner reported QCY app Left 100% / Right 50% while the earbuds were connected to Mac audio and the phone app was disconnected. The same read-only workflow retrieved the connected A002 peripheral, subscribed and sent one battery query: sequence `5A`, `FE DC BA C0 FF 00 04 5A FE 01 2F EF`. The response was `FE DC BA 00 FF 00 07 00 5A 2F 03 64 32 00 EF` (`100,50,0`). The owner confirmed Mac audio continued normally in both earbuds during the 6.7-second BLE interval. Together, the two unequal comparisons verify the first two bytes as Left and Right, with observed nonzero values matching displayed percentages. They do not establish quantization, reporting delay, true zero versus unavailable, behavior with one side in the case, or the meaning of byte three. The read session was explicitly closed.

## v0.2.1 installed application acceptance · 2026-12-10

The reviewed v0.2.1 source built as an arm64 Release app with bundle ID `org.qcymac.companion`, version `0.2.1`, Bluetooth permission description and valid local ad-hoc signature. The public target has no `CFBundleIconFile` and no ICNS dependency. The `qcy-discovery` CLI build succeeded and all 31 offline tests passed (13 RCSP, 18 QCYKit). The installed private visual build was preserved separately; no icon or application bundle belongs in this publication checkout.

Inventory found 18 `QCY-Mac.app` bundles across Applications, the project build output and temporary project build directories. Seventeen obsolete bundles were removed individually after verification; surrounding build caches and source trees were kept. The fresh Release bundle was copied to the installed path, then its temporary bundle was removed. Launch Services and Spotlight were refreshed; exact-name indexing resolves only the installed app. The installed executable was launched by exact path and process inspection confirmed its location. Finder's Applications folder visibly shows the custom app icon. About displayed QCY-Mac Version 0.2.1 (1); the panel header and About view rendered the bundled waveform artwork. The owner confirmed the monochrome waveform glyph in the menu bar and the custom waveform app icon in Spotlight search. `QCY-Mac.icns` at the repository root is unchanged.

An initial live connection reached “Choose earbuds” but exposed a UI omission: the redesigned panel had no candidate rows even though `EarbudSession` was in `.selecting`. The previous compact chooser had been omitted during the panel rewrite. A focused accessible device list was restored, the 31-test suite, CLI and Release builds passed again, and the installed app was replaced with that build. The final chooser found “QCY MeloBuds N20 Pro-APP”; selecting it connected successfully without interrupting Mac audio. After quitting, the owner launched QCY-Mac through Spotlight and confirmed the 0.2.1 version; the disconnected panel appeared.

| GUI check | Result and evidence |
|---|---|
| Disconnected view and device choice | Disconnected view showed unavailable batteries and disabled modes. The candidate chooser displayed the discovered N20 Pro and selected it successfully. |
| Connected battery UI | Fresh Left 90% / Right 40% were shown with progress bars. Later the app showed Left 90% / Right 30%, demonstrating an automatic battery refresh during the session. No timestamp or manual refresh control was visible. No case percentage was shown. |
| Adaptive ANC | Device confirmation appeared; owner reported audible ANC and uninterrupted playback. |
| Noisy levels 1, 2 and 3 | Each setting was device-confirmed; owner reported audible scene/level changes and uninterrupted playback. |
| Commuting levels 1, 2 and 3 | Level 1, 2, 3, 2 downward and 1 downward were device-confirmed; owner reported audible changes and uninterrupted playback. |
| Normal and Transparency | Both were device-confirmed; owner reported ANC off in Normal, ambient sound in Transparency, and uninterrupted playback. |
| Session memory | Returning to ANC from Transparency restored Adaptive. Commuting restored level 1; Noisy restored level 3 after scene changes. These values matched the last confirmed per-scene values in the current session. |
| BLE disconnect/reconnect | Disconnecting QCY-Mac's BLE control link left ordinary Mac audio playing in both earbuds (owner-confirmed). Reconnection through the candidate chooser succeeded, refreshed battery to 90/30, and retrieved Normal. Owner confirmed audio remained uninterrupted and Normal was restored. |
| Settings and About | Settings showed Launch at login off, Icon only selected, Individual percentages available, and the unresolved zero-reading note. About showed version 0.2.1 (1) and the custom icon. Launch at login was not enabled or tested. |
| Appearance | Dark and Light panels were visually inspected; the system was restored to Dark. |
| Quit/relaunch | Quit closed the app; the owner launched it through Spotlight and confirmed version 0.2.1. |


## Checkpoint 8 final visual and functional review · 2026-12-10

The owner accepted the v0.2.1 visual direction and authorized final review. Source inspection and the local installed preview confirm the compact same-row battery layout, neutral dark frosted panel, blue confirmed-control surfaces, high-contrast footer actions in Settings / Quit / About order, the locally tested application icon, and separate monochrome waveform status symbol. A duplicate-corner defect was traced to the macOS 26+ panel combining the native `glassEffect` edge with a second explicit rounded stroke. Removing that redundant stroke leaves one panel edge at each corner; fallback rendering for older systems remains unchanged.

The functional evidence remains the owner-confirmed v0.2.0/v0.2.1 hardware record above: all nine verified noise configurations, scene and level memory, uninterrupted audio, BLE disconnect/reconnect, case recovery, Bluetooth off/on, sleep/wake, quit/relaunch, appearance and error handling passed. Battery refresh is covered by the 31-test offline suite and the owner-observed connected refreshes. The red <=20% bar branch and ambiguous-zero handling are source/preview checks only because no verified low-battery hardware value was available during this review. Launch at login remains intentionally untested. The CLI and arm64 Release build pass, the installed signature is valid, and no new hardware command was transmitted. Checkpoint 8 is prepared but not committed or pushed.

The publication review excludes raw captures, Android reports, diagnostic logs, identifiers, credentials, build products and restricted artwork from Git.
