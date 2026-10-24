#!/usr/bin/env python3
"""Extract UTF-16LE strings from a BCD file.

BCD stores its string data as UTF-16LE, so `strings` (which looks for ASCII)
shows almost nothing. This walks the file and pulls out runs of printable
UTF-16 characters, then highlights the entries that describe what the loader
is told to load.

Usage: bcd-strings.py <path-to-BCD-copy>
"""

import re
import sys


def extract_utf16_strings(data: bytes, min_len: int = 4):
    """Return every run of printable UTF-16LE characters at least min_len long."""
    out = []
    i = 0
    n = len(data)
    while i + 1 < n:
        # Printable ASCII with a zero high byte == UTF-16LE letter.
        if 0x20 <= data[i] < 0x7F and data[i + 1] == 0x00:
            j = i
            chars = []
            while j + 1 < n and 0x20 <= data[j] < 0x7F and data[j + 1] == 0x00:
                chars.append(chr(data[j]))
                j += 2
            s = "".join(chars)
            if len(s) >= min_len:
                out.append(s)
            i = j
        else:
            i += 1
    return out


def main() -> int:
    if len(sys.argv) < 2:
        print("usage: bcd-strings.py <bcd-file>")
        return 1

    path = sys.argv[1]
    try:
        with open(path, "rb") as fh:
            data = fh.read()
    except OSError as exc:
        print(f"cannot read {path}: {exc}")
        return 1

    print(f"  BCD size: {len(data)} bytes")
    strings = extract_utf16_strings(data)

    uniq = list(dict.fromkeys(strings))
    print(f"  UTF-16 strings found: {len(strings)} ({len(uniq)} unique)")
    print()

    # What matters for a non-booting machine: which path and which volume the
    # loader is pointed at.
    interesting = [
        s for s in uniq
        if re.search(r"\\\\|windows|system|boot|device|partition|osload|sdk|"
                     r"default|ramdisk|resume|identifier|element", s, re.I)
    ]
    print("  --- strings mentioning paths, devices or loaders ---")
    for s in interesting:
        print("   ", s)
    print()

    print("  --- first 60 unique strings ---")
    for s in uniq[:60]:
        print("   ", s)
    return 0


if __name__ == "__main__":
    sys.exit(main())
