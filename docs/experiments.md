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

- **Prepare.** Note the original mode, scene and transparency level. In ANC open the scene choices. Use the exact labels displayed on this firmware. If scenes or transparency adjustments are absent, record which control is unavailable and skip that subtest.
- **Do.** With ANC held fixed choose two available scenes, A and B. Set A, wait, then tap B → A → B → A. Mark before and after each selection. Switch to Transparency in a separately marked action. Choose two adjacent levels and perform low → high → low twice, starting at low. If using a slider, release at the recorded level. Mark any Apply tap separately. Restore original values and mode.
- **Collect and compare.** Extract once if both subtests fit. Compare repeats within each fixed mode. Isolate mode-entry traffic using EXP-003 and separate drag updates from the settled value.
- **Success.** Each tested scene or level has a repeatable distinguishing value with the mode fixed and the original value returns on reversal. Evaluate scene and level independently.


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
