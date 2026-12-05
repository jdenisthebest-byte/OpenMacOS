#!/usr/bin/env python3
"""Record AppIntents undefined symbol-table entries from local Intel Ghostty."""
import argparse
import hashlib
import json
import mmap
from pathlib import Path
import struct

X86_64 = 0x01000007
LOADS = {0xc, 0x80000018, 0x8000001f, 0x20, 0x80000023}


def audit(path):
    with path.open("rb") as handle, mmap.mmap(handle.fileno(), 0, access=mmap.ACCESS_READ) as data:
        offset, length = 0, len(data)
        if data[:4] in (b"\xca\xfe\xba\xbe", b"\xca\xfe\xba\xbf"):
            size = 20 if data[3] == 0xbe else 32
            form = ">IIIII" if size == 20 else ">IIQQII"
            count, = struct.unpack_from(">I", data, 4)
            if count > 64 or 8 + count * size > len(data):
                raise ValueError("bad slice table")
            for i in range(count):
                cpu, _, start, span, *_ = struct.unpack_from(form, data, 8 + i * size)
                if cpu == X86_64:
                    offset, length = start, span
                    if start < 8 + count * size or span > len(data) - start:
                        raise ValueError("bad Intel slice")
                    break
            else:
                raise ValueError("missing Intel slice")
        if length < 32 or data[offset:offset+4] != b"\xcf\xfa\xed\xfe":
            raise ValueError("expected native-endian 64-bit Mach-O")
        magic, cpu, _, kind, count, span, flags, _ = struct.unpack_from("<8I", data, offset)
        if cpu != X86_64 or kind != 2 or not (flags & 0x80):
            raise ValueError("expected Intel two-level-namespace executable")
        if span > length - 32 or count > span // 8:
            raise ValueError("bad load command table")
        cursor = offset + 32
        dylibs, sym, dyn = [], None, None
        for _ in range(count):
            if cursor + 8 > offset + 32 + span:
                raise ValueError("truncated load command")
            command, size = struct.unpack_from("<2I", data, cursor)
            if size < 8 or cursor + size > offset + 32 + span:
                raise ValueError("bad load command size")
            if command in LOADS:
                if size < 25:
                    raise ValueError("bad load name command")
                name_offset, = struct.unpack_from("<I", data, cursor+8)
                if not 24 <= name_offset < size:
                    raise ValueError("bad load name offset")
                end = data.find(b"\0", cursor+name_offset, cursor+size)
                if end < 0:
                    raise ValueError("unterminated load name")
                dylibs.append(data[cursor+name_offset:end].decode("utf-8"))
            elif command == 2 and size >= 24:  # LC_SYMTAB
                sym = struct.unpack_from("<4I", data, cursor+8)
            elif command == 0xb and size >= 80:  # LC_DYSYMTAB
                dyn = struct.unpack_from("<2I", data, cursor+24)
            cursor += size
        if not sym or not dyn:
            raise ValueError("no symbol-table data")

        symoff, nsyms, stroff, strsize = sym
        first, count = dyn
        if symoff > length or nsyms > (length - symoff) // 16 or first + count > nsyms or (
            stroff > length or strsize > length - stroff
        ):
            raise ValueError("bad symbol table bounds")
        symbols = {}
        for n in range(first, first+count):
            string, ntype, _, desc, _ = struct.unpack_from("<IBBHQ", data, offset+symoff+n*16)
            ordinal = desc >> 8
            if ntype & 0xe or not 1 <= ordinal <= min(253, len(dylibs)):
                continue
            dylib = dylibs[ordinal-1]
            if "/AppIntents.framework/" not in dylib:
                continue
            end = data.find(b"\0", offset+stroff+string, offset+stroff+strsize)
            if end == -1:
                raise ValueError("bad symbol name offset")
            symbol = data[offset+stroff+string:end].decode("utf-8")
            symbols[symbol] = "weak-reference" if desc & 0x40 else "strong-reference"
        return {
            "architecture": "x86_64",
            "executable_sha256": hashlib.sha256(data).hexdigest(),
            "method": "LC_SYMTAB / LC_DYSYMTAB undefined entries; two-level library ordinal. "
                      "Not an analysis of runtime calls or a claim of ABI coverage.",
            "appintents_undefined_symbol_count": len(symbols),
            "symbols": dict(sorted(symbols.items())),
        }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ghostty_executable", type=Path)
    args = parser.parse_args()
    try:
        print(json.dumps(audit(args.ghostty_executable), indent=2))
    except (OSError, ValueError, struct.error) as error:
        parser.exit(1, f"AppIntents audit: {error}\n")
