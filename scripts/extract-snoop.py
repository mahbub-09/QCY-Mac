#!/usr/bin/env python3
"""Copy one Bluetooth snoop member from a local Android report. Never unpack the report."""
import argparse
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import tempfile
import zipfile


def is_snoop(member):
    name = PurePosixPath(member.filename).name
    return not member.is_dir() and re.fullmatch(
        r"btsnoop_hci(?:[-_][\w.-]+)?\.log(?:\.last)?|[\w.-]+\.btsnoop", name, re.I
    )


def extract(report, output, member_name):
    with zipfile.ZipFile(report) as archive:
        matches = [m for m in archive.infolist() if is_snoop(m)]
        if member_name:
            matches = [m for m in matches if m.filename == member_name]
        if len(matches) != 1:
            names = "\n".join(repr(m.filename) for m in matches)
            raise ValueError(f"Found {len(matches)} matching snoop members. Select one with --member.\n{names}")
        with archive.open(matches[0]) as source, tempfile.NamedTemporaryFile(dir=output.parent) as temp:
            header = source.read(16)
            if len(header) != 16 or header[:12] != b"btsnoop\0\0\0\0\x01":
                raise ValueError("Selected member lacks a BTSnoop version 1 header.")
            temp.write(header)
            shutil.copyfileobj(source, temp)
            temp.flush()
            os.link(temp.name, output)  # Atomic and fails if destination already exists.


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--member", help="exact archive member when several captures exist")
    args = parser.parse_args()
    try:
        extract(args.report, args.output, args.member)
    except (ValueError, OSError, RuntimeError, zipfile.BadZipFile) as error:
        parser.exit(1, f"{error}\n")
