#!/usr/bin/env python3
"""Print a local TSV timeline of ATT writes and notifications from an offline capture."""
import argparse
from pathlib import Path
import subprocess

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("capture", type=Path)
parser.add_argument("--link", type=lambda s: int(s, 0), help="HCI connection handle for this run")
parser.add_argument("--values", action="store_true", help="include private application bytes on selected link")
args = parser.parse_args()
if args.values and args.link is None:
    parser.error("--values requires --link")
display = "btatt.opcode in {0x12,0x52,0x1b,0x1d} && btatt.value"
if args.link is not None:
    display += f" && bthci_acl.chandle == {args.link}"
fields = ["frame.number", "frame.time_epoch", "frame.time_relative", "bthci_acl.chandle",
          "btatt.opcode", "btatt.handle", "btatt.value"]
command = ["tshark", "-n", "-r", str(args.capture.resolve()), "-Y", display, "-T", "fields"]
for field in fields:
    command.extend(["-e", field])
print("frame\tepoch\telapsed\tlink\tatt\thandle\tkind\topcode\tsequence\tdetail" +
      ("\tvalue" if args.values else ""))
try:
    with subprocess.Popen(command, stdout=subprocess.PIPE, text=True) as process:
        for line in process.stdout:
            *columns, value = line.rstrip("\n").split("\t")
            kind, opcode, sequence, detail = "other", "-", "-", "-"
            try:
                data = bytes.fromhex(value)
            except ValueError:
                data = b""
            if data.startswith(bytes.fromhex("fedcba")):
                kind = "incomplete-or-unknown"
                if (len(data) >= 9 and len(data) == 8 + int.from_bytes(data[5:7], "big")
                        and data[-1] == 0xEF):
                    params = data[7:-1]
                    if data[3] in (0x80, 0xC0):
                        kind, opcode, sequence = "command", data[4:5].hex(), params[:1].hex()
                        if data[4] == 0xFF and params[1:] == bytes.fromhex("fe012f"):
                            detail = "battery-query"
                    elif data[3] == 0 and len(params) >= 2:
                        kind, opcode, sequence = "response", data[4:5].hex(), params[1:2].hex()
                        if data[4] == 0xFF and params[0] == 0 and params[2:4] == bytes([0x2F, 3]) and len(params) == 7:
                            detail = "battery-raw=" + ",".join(str(v) for v in params[4:])
            print("\t".join(columns + [kind, opcode, sequence, detail] + ([value] if args.values else [])))
        raise SystemExit(process.wait())
except OSError as error:
    parser.exit(1, f"{error}\n")
