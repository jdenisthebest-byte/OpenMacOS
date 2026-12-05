#!/usr/bin/env python3
"""Add an LC_REEXPORT_DYLIB to zeroed load-command space in an unsigned Intel dylib."""
import argparse
import hashlib
from pathlib import Path
import struct


def append_reexport(original, expected, identifier, library):
    if hashlib.sha256(original).hexdigest() != expected:
        raise ValueError("unexpected original dylib")
    magic, arch, _, kind, count, size, flags, _ = struct.unpack_from("<8I", original)
    if (magic, arch, kind) != (0xfeedfacf, 0x01000007, 6):
        raise ValueError("expected a thin x86_64 Mach-O dylib")
    end = 32 + size
    cursor = 32
    first_section = len(original)
    found = None
    for _ in range(count):
        command, length = struct.unpack_from("<2I", original, cursor)
        if length < 8 or cursor + length > end:
            raise ValueError("invalid input load command")
        if command == 0x1d:
            raise ValueError("signed input is unsupported")
        if command in (0xd, 0x8000001f):
            text = cursor + struct.unpack_from("<I", original, cursor + 8)[0]
            name = original[text:cursor + length].split(b"\0", 1)[0].decode()
            if command == 0xd:
                found = name
            if command == 0x8000001f and name == library:
                raise ValueError("dylib already reexports this library")
        if command == 0x19:
            sections = struct.unpack_from("<I", original, cursor + 64)[0]
            for section in range(sections):
                position = struct.unpack_from("<I", original, cursor + 72 + 80 * section + 48)[0]
                if position:
                    first_section = min(first_section, position)
        cursor += length
    if cursor != end or found != identifier:
        raise ValueError("unexpected load layout or identifier")
    payload = library.encode() + b"\0"
    length = (24 + len(payload) + 7) & ~7
    if end + length > first_section or any(original[end:end + length]):
        raise ValueError("insufficient unused load-command space")
    result = bytearray(original)
    result[end:end + length] = struct.pack("<6I", 0x8000001f, length, 24, 0, 0x10000, 0x10000) + payload.ljust(length - 24, b"\0")
    struct.pack_into("<3I", result, 16, count + 1, size + length, flags & ~0x100000)
    return bytes(result)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("sha256")
    parser.add_argument("identifier")
    parser.add_argument("library")
    args = parser.parse_args()
    args.output.write_bytes(append_reexport(args.source.read_bytes(), args.sha256, args.identifier, args.library))
