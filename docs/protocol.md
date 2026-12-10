# Protocol evidence

## Confirmed in the initial capture

TShark decoded a primary GATT service with two characteristics. A characteristic is a named endpoint. Its value handle is the numeric slot used on this connection.

| Frame | UUID | Handle | Observation |
| --- | --- | --- | --- |
| 689 | A002 | 0004–0009 | Primary service range |
| 716 | 0001 | declaration 0005, value 0006 | Property 04, Write Without Response |
| 716 | 0002 | declaration 0007, value 0008 | Property 10, Notify |
| 723 | 2902 | 0009 | Client Characteristic Configuration Descriptor |

Frame 747 enables notifications on the descriptor. Frame 1132 is an ATT Write Command (52 hex). Frame 1147 is an ATT Handle Value Notification (1B hex) about 68 ms later. The write property describes the absence of an ATT acknowledgement. The application receives its own reply on the notification characteristic.

| Frame | Prefix | Flags | Opcode | Parameter length | Parameters | End |
| --- | --- | --- | --- | --- | --- | --- |
| 1132 | FE DC BA | C0 | FF | 00 04 | 71 FE 01 2F | EF |
| 1147 | FE DC BA | 00 | FF | 00 07 | 00 71 2F 03 46 46 00 | EF |

For all 71 marked ATT values the total byte count equals eight plus the two-byte big-endian parameter length, and the final byte is EF. There are 43 C0 writes, 27 notifications starting with flag 00 and one notification with flag 80 (frame 1632). Of the writes, 41 use opcode FF and the inner prefix FE 01. The other two use opcodes 03 and C0 during startup. The action behind frame 1632 is unknown.

Nine requests for item 2F have matching replies. The first two pairs are 754/762 and 760/766. Seven more begin with 920/924 at 7.786 seconds and end with 1840/1850 at 187.857 seconds. Those seven requests are 30.00–30.02 seconds apart, with sequence bytes 70 through 76 hex. Each reply echoes the request sequence after an initial zero and returns the same three data bytes.

## Interpretation and open questions

The flags and field order agree with PairFree's RCSP implementation. It reads bit 7 as command, bit 6 as reply requested, and the first response parameter as status. In the example, 71 is the transaction sequence, 2F the likely battery item, and 03 the apparent item length. The two 46 bytes each equal 70 decimal, matching the owner's observation of the official app. Equal values cannot distinguish the sides. Upstream code suggests left, right, case and treats zero as unavailable. Whether the final zero has that meaning on this firmware needs a controlled observation.

The startup burst precedes the periodic queries. The capture alone cannot establish whether a freshly connected Mac can issue the battery query immediately. That initial capture had no user-action timeline. EXP-003 subsequently identified the three fixed noise-mode writes.

## Accounting for L2CAP

The file contains 1,872 packets over 194.880533 seconds. All 945 HCI ACL packets decode to L2CAP. Of these, 103 carry ATT, 61 RFCOMM (including 47 HFP), 8 SDP, 16 AVDTP and 12 AVCTP (including 12 AVRCP). The remaining 745 end at L2CAP in TShark's hierarchy.

- **52 signaling frames** use fixed channel 0001. Decoded signaling codes cover connection, configuration, disconnection and information exchange.
- **693 frames** share ACL handle 0EDC. Their apparent channel IDs all end in FF, and the high byte usually advances like a counter (frames 72–74 give 06FF, 07FF, 08FF). This is consistent with a controller diagnostic stream. HciScope independently identifies this handle as a Qualcomm controller logging convention. The individual records have not been decoded. [HciScope vendor notes](https://github.com/kellyiscute/hciscope#features)
- A capture-wide byte search for FE DC BA matched 71 frames, all under ATT. There is no positive evidence of missed RCSP commands on RFCOMM or the residual L2CAP traffic. This search detects a contiguous signature within a packet. An unrelated encoding or a header split across packets could escape it.

## External source review

**PairFree.** At revision `aca5612a`, its Kotlin serializer and parser implement the observed flags, length and sequence layout. Its QCY session routes settings through different paths by model. The earbuds battery decoder uses the lower seven bits of each byte and maps them in left/right/case order. Its catalog lists 8079 as JieLi and explicitly marks the N20 Pro untested. PairFree identifies its project license as GPL-3.0-or-later with separately identified exceptions. We used the implementation for comparison and copied no source. [Framing code][frame] · [JieLi session][session] · [Battery decoder][battery] · [Device catalog][catalog] · [License statement][license]

**jieli-ota-linux.** The Python packet builder shares the delimiters and big-endian length, but writes the opcode before the flags and uses different flag bits. Its implemented transport is Classic SPP. Its BLE class is a placeholder. The README reports testing with BR36 (AC700N) firmware and gives an informal permission statement. No N20 Pro test or standard license identifier was found in the reviewed material. This implementation is unsuitable for the captured GATT exchange. No firmware tool was run or adopted. [Packet builder and transports](https://github.com/francklefevre/jieli-ota-linux/blob/master/jl_ota.py) · [Testing and license statement](https://github.com/francklefevre/jieli-ota-linux/blob/master/README.md)

[frame]: https://github.com/Omega-Destroyer/PairFree/blob/aca5612a41536342e00aecc9a1c8517cd2c48f45/android/protocol/src/main/kotlin/io/github/omegadestroyer/pairfree/protocol/qcy/RcspFrame.kt
[session]: https://github.com/Omega-Destroyer/PairFree/blob/aca5612a41536342e00aecc9a1c8517cd2c48f45/android/protocol/src/main/kotlin/io/github/omegadestroyer/pairfree/protocol/qcy/QcyJieliSession.kt
[battery]: https://github.com/Omega-Destroyer/PairFree/blob/aca5612a41536342e00aecc9a1c8517cd2c48f45/android/protocol/src/main/kotlin/io/github/omegadestroyer/pairfree/protocol/qcy/QcySession.kt
[catalog]: https://github.com/Omega-Destroyer/PairFree/blob/aca5612a41536342e00aecc9a1c8517cd2c48f45/docs/devices/qcy.md
[license]: https://github.com/Omega-Destroyer/PairFree/blob/aca5612a41536342e00aecc9a1c8517cd2c48f45/README.md#license

## Noise control on the N20 Pro

EXP-003 on firmware V2.2.11 identified RCSP opcode **FF**, QCY item **17**, carrying **three value bytes**. All numbers below are hexadecimal. The [seven annotated exchanges](experiments.md#exp-003-results) include the baseline and two complete cycles.

| Destination selected in official app | Value bytes observed twice | First byte |
|---|---|---|
| Normal | 02 00 00 | 02 |
| ANC | 01 05 00 | 01 |
| Transparency | 03 01 04 | 03 |

**Write.** The phone used ATT Write Without Response on A002/0001. After the RCSP header, flags C0 request a reply, FF identifies the outer command, and 00 06 counts the sequence byte, item 17, value length 03 and three value bytes. EF terminates the frame.

**Reply.** A002/0002 delivered a frame with flags 00, opcode FF and parameter length 00 02. Its two parameters were status 00 and the original sequence. This matched the request and carried no mode value. A client can correlate this reply by opcode and sequence and check status.

**Separate device state report.** A second notification on 0002 used flags 80, opcode FF and parameter length 00 06. Its parameters were a device-generated sequence followed by 17 03 and the selected three bytes. The device sequences ran from 33 to 39 across the seven marked actions. The reply-request bit was clear. Treat this notification as a state update and correlate by item, value and time. Its independent sequence does not echo the write. A missing state report would leave state confirmation open even if the status reply arrived.

**Upstream cross-check.** PairFree's QCY session constructs its newer noise item from mode, scene and level. Its JieLi session wraps an item and its byte count in a custom RCSP command and distinguishes status replies from device-originated commands, replying to the latter when the reply-request bit is set. This agrees with the captured envelope and provides candidate meanings for the last two value bytes. EXP-003 deliberately held scene and level fixed, so their independent effects and valid ranges remain unknown. PairFree also has other model-specific paths. This result applies to the tested N20 Pro configuration. [QCY mode construction](https://github.com/Omega-Destroyer/PairFree/blob/aca5612a41536342e00aecc9a1c8517cd2c48f45/android/protocol/src/main/kotlin/io/github/omegadestroyer/pairfree/protocol/qcy/QcySession.kt#L507-L524) · [RCSP wrapping and receive handling](https://github.com/Omega-Destroyer/PairFree/blob/aca5612a41536342e00aecc9a1c8517cd2c48f45/android/protocol/src/main/kotlin/io/github/omegadestroyer/pairfree/protocol/qcy/QcyJieliSession.kt#L236-L285)

**Current-state read.** Android frame 833 used `FE DC BA C0 FF 00 04 9B FE 01 17 EF`. Frame 839 returned `FE DC BA 00 FF 00 07 00 9B 17 03 02 05 00 EF`. The reply contains status, echoed sequence, item 17, length 03 and three raw bytes. Interpret the first value byte as the reported mode and preserve the trailing bytes. A set command is confirmed only by the full requested three-byte value in a subsequent device state report after a matching success ACK.

**macOS verification.** The Mac read Normal and completed nine owner-confirmed changes on firmware V2.2.11, including three during playback. See the [complete packets and callback latencies](experiments.md#live-macos-noise-control-verification). Battery fields remain in raw wire order and EXP-002 is postponed.

## EXP-004 · ANC scene and level fields

On the same N20 Pro and firmware, the owner reported that QCY app 4.0.7 exposed Adaptive, Noisy and Commuting under ANC. Adaptive had no bar control; Noisy and Commuting each had three unlabeled bars, with B1 selected on entry. Transparency had no additional controls. These are observations of the app UI on this unit.

The marked capture independently varied item 17's second and third value bytes:

| App selection | Item 17 value bytes | Evidence |
|---|---|---|
| Adaptive | `01 05 00` | M3, write frame 2387 at 387.717 s; state frame 2410 at 388.683 s |
| Noisy B1 / B2 / B3 | `01 01 00` / `01 01 01` / `01 01 02` | Frames 3055 / 3167 / 3308 at 614.563 / 656.555 / 697.546 s; reversals reproduced values |
| Commuting B1 / B2 / B3 | `01 02 00` / `01 02 01` / `01 02 02` | Frames 3830 / 3959 / 4023 at 835.282 / 863.995 / 884.538 s; reversals reproduced values |
| Normal | `02 00 00` | Frame 4544 at 1021.455 s |
| Transparency | `03 01 04` | Frame 4817 at 1094.343 s |

For the tested app settings, byte one selects Normal/ANC/Transparency, byte two distinguishes the ANC scene, and byte three selects B1/B2/B3 for Noisy and Commuting. The mapping is supported by marked single-control changes, reversals, matching app display and state reports. Adaptive's hidden/unsupported level range was not probed. Transparency exposes no scene or intensity control in this app version.

Switching through Normal and Transparency restored the prior Commuting B2 and Noisy B2 selections on return. The controlled setting writes used item 17. Background item reads and unrelated device notifications were also present; no other setting write was identified. Across the selected capture link, all 40 item 17 writes had a sequence-matched status `00` ACK and a subsequent matching item 17 state notification. This is Android app capture evidence, not a macOS write test. Keep these values in protocol research until the owner separately approves their implementation; do not send unverified variations from the Mac. Detailed procedure and evidence limits are recorded in [EXP-004](experiments.md#exp-004-anc-scenes-and-transparency-adjustments).

## EXP-005 · macOS command verification, partial

Using the typed CLI model, macOS sent eight configurations already documented by EXP-003/004: Adaptive; Noisy levels 1, 2, 3, 2, 1; and Commuting levels 1, 2. Every transaction used opcode `FF`, item `17`, value length `03`, and a fresh sequence from `58` through `5F`. Each received a sequence-matched status `00` acknowledgement and an independent item 17 state notification with the requested three bytes. Full TX frames and per-command elapsed times are in the [EXP-005 record](experiments.md#exp-005-macos-advanced-anc-verification--paused-after-shutdown-event). These were live macOS writes, distinct from the Android app capture and offline tests.

After Commuting level 2 was confirmed, the CLI link dropped; the owner reports an actual shutdown voice prompt and manual power-on. A subsequent state read reported Commuting level 2, but the order of that read relative to manual power-on is unverified. No cause is established and no additional setting writes were sent. Treat EXP-005 as paused pending investigation; do not describe full power-cycle persistence as verified.

## EXP-005 completion update

The resumed EXP-005 run supersedes the paused status above. The owner reports automatic power-off after five minutes without a normal Bluetooth connection. The earlier BLE-only session lacked ordinary audio connectivity, making that behavior the leading explanation for the shutdown, not a measured causal determination. All nine documented configurations were verified during continuous Mac playback: 11 resumed writes received success ACKs and matching independent state reports, and the owner confirmed audible changes and uninterrupted playback after each. The first BLE session lasted 321.6 seconds with no shutdown; controlled BLE reconnection retained Noisy 3. Normal was restored and audibly confirmed at the end. Battery raw fields remained `100,100,0`. All 20 offline tests and CLI/Release builds pass. The shared retrieval improvements remain available; reconnect solely by identifier without advertisements remains untested. The installed v0.1.0 app is unchanged and all implementation/documentation changes remain uncommitted. SwiftUI integration can now be planned after review, with the persistence and compatibility limits documented in the complete experiment record. See [complete results](experiments.md#exp-005-resumed-with-ordinary-audio-connected).

The v0.2.0 GUI acceptance used only the nine previously verified item 17 tuples; no new protocol commands were introduced. Owner-reported GUI changes matched the documented device configurations and remained compatible with continuous audio. Abnormal response paths remain offline-test evidence, not additional live protocol claims.

## EXP-002 resumed battery evidence

Two unequal observations with independent app labels verify item 2F field one=Left and field two=Right on the tested pair. First, QCY showed Left 50% / Right 70%; Android replies and a Mac read-only query returned `50,70,00` (Mac sequence `61`, fields `32 46 00`). In the reverse comparison, QCY showed Left 100% / Right 50%, and the Mac query returned `64 32 00` (sequence `5A`). The owner reported uninterrupted audio during the 6.7-second Mac BLE read. These nonzero raw values matched the displayed percentages. Earlier `60,00,00` and `50,00,00` reports while one bud was unavailable suggest zero can accompany missing data, but actual 0% versus unavailable is not distinguished. Byte three has no confirmed meaning; quantization, delay, case behavior and one-side-in-case handling remain open. The v0.2.1 preview may label the first two fields and show the observed nonzero values as percentages while retaining raw zero.

