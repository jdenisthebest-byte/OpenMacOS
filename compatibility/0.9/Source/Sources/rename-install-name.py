#!/usr/bin/env python3
"""Relocate an unsigned Mach-O compatibility provider without touching its code."""
import argparse
import hashlib
from pathlib import Path
import struct


def relocated(data, expected_hash, old, new):
    if hashlib.sha256(data).hexdigest() != expected_hash:
        raise ValueError("unexpected stock provider")
    magic, arch, _, kind, count, size = struct.unpack_from("<6I", data)
    if (magic, arch, kind) != (0xfeedfacf, 0x01000007, 6):
        raise ValueError("expected a thin Intel dylib")
    offset = 32
    destination = None
    for _ in range(count):
        command, width = struct.unpack_from("<2I", data, offset)
        if width < 8 or offset + width > 32 + size:
            raise ValueError("malformed load commands")
        if command == 0x1d:
            raise ValueError("signed provider cannot be relocated")
        if command == 0xd:
            start = offset + struct.unpack_from("<I", data, offset + 8)[0]
            stop = offset + width
            if data[start:stop].split(b"\0", 1)[0] != old.encode():
                raise ValueError("unexpected install name")
            destination = start, stop
        offset += width
    if not destination or offset != 32 + size:
        raise ValueError("missing install name")
    start, stop = destination
    updated = new.encode() + b"\0"
    if len(updated) > stop - start:
        raise ValueError("new install name will not fit")
    result = bytearray(data)
    result[start:stop] = updated.ljust(stop - start, b"\0")
    return result


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("source", type=Path)
    p.add_argument("output", type=Path)
    p.add_argument("sha256")
    p.add_argument("old")
    p.add_argument("new")
    opts = p.parse_args()
    opts.output.write_bytes(relocated(opts.source.read_bytes(), opts.sha256, opts.old, opts.new))
