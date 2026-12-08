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
