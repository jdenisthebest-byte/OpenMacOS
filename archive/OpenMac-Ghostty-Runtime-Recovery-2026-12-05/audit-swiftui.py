#!/usr/bin/env python3
"""Audit x86-64 direct SwiftUI imports against one exact Mach-O provider."""
import json
import struct
import sys
from pathlib import Path

CPU_X86_64 = 0x01000007
DYLIB_COMMANDS = {0xc, 0x80000018, 0x8000001f, 0x20, 0x80000023}

class MachO:
    def __init__(self, path):
        self.data = Path(path).read_bytes()
        if self.data[:4] in (b"\xca\xfe\xba\xbe", b"\xca\xfe\xba\xbf"):
            wide = self.data[3] == 0xbf
            step = 32 if wide else 20
            for i in range(self.unpack(">I", 4)[0]):
                at = 8 + i * step
                cpu, _, start, size = self.unpack(">IIQQ" if wide else ">IIII", at)
                if cpu == CPU_X86_64:
                    self.data = self.take(start, size)
                    break
            else:
                raise ValueError("universal Mach-O has no x86-64 slice")
        magic, cpu, _, _, ncmd, nbytes = self.unpack("<6I", 0)
        if magic != 0xfeedfacf or cpu != CPU_X86_64:
            raise ValueError("expected little-endian x86-64 Mach-O")
        self.commands = []
        at = 32
        for _ in range(ncmd):
            cmd, size = self.unpack("<II", at)
            if size < 8 or at + size > 32 + nbytes:
                raise ValueError("malformed Mach-O command")
            self.take(at, size)
            self.commands.append((cmd, at, size))
            at += size
        if at != 32 + nbytes:
            raise ValueError("inconsistent Mach-O command size")

    def take(self, at, count):
        if at < 0 or count < 0 or at + count > len(self.data):
            raise ValueError("Mach-O range outside file")
        return self.data[at:at+count]

    def unpack(self, fmt, at):
        return struct.unpack(fmt, self.take(at, struct.calcsize(fmt)))

    def string(self, at, end):
        n = self.data.find(b"\0", at, end)
        if n < 0 or not 0 <= at <= n < end:
            raise ValueError("invalid Mach-O C string")
        return self.data[at:n].decode("ascii"), n + 1

    def swiftui_imports(self):
        libs = [self.string(at + self.unpack("<I", at + 8)[0], at + size)[0]
                for cmd, at, size in self.commands if cmd in DYLIB_COMMANDS]
        ords = [i for i, s in enumerate(libs, 1) if "/SwiftUI.framework/" in s]
        if len(ords) != 1:
            raise ValueError("expected one direct SwiftUI dependency")
        (ptr,) = [at for cmd, at, _ in self.commands if cmd == 0x80000034]
        base, size = self.unpack("<II", ptr + 8)
        self.take(base, size)
        version, _, imports, strings, count, fmt, symfmt = self.unpack("<7I", base)
        step = {1: 4, 2: 8, 3: 16}.get(fmt)
        if version or symfmt or not step or imports+count*step > size or strings >= size:
            raise ValueError("unsupported chained-fixups format")
        groups = {"strong": set(), "weak": set()}
        for idx in range(count):
            at = base + imports + idx*step
            if fmt == 3:
                val, name = self.unpack("<II", at)
                ordinal, weak = val & 0xffff, val & (1 << 16)
            else:
                (val,) = self.unpack("<I", at)
                ordinal, weak, name = val & 0xff, val & (1 << 8), val >> 9
            if ordinal == ords[0]:
                name = self.string(base + strings + name, base + size)[0]
                groups["weak" if weak else "strong"].add(name)
        return groups

    def exports(self):
        ranges = [self.unpack("<II", at + 8) for cmd, at, _ in self.commands
                  if cmd == 0x80000033]
        if not ranges:
            ranges = [self.unpack("<II", at + 40) for cmd, at, _ in self.commands
                      if cmd in (0x22, 0x80000022)]
        ((base, size),) = [item for item in ranges if item[1]]
        end = base + size
        self.take(base, size)

        def uleb(at):
            val = shift = 0
            while at < end and shift < 70:
                b = self.data[at]
                at += 1
                val |= (b & 0x7f) << shift
                if b < 0x80:
                    return val, at
                shift += 7
            raise ValueError("invalid export trie ULEB")

        exports = set()
        pending = [(base, "", frozenset())]
        while pending:
            node, prefix, parents = pending.pop()
            at = node
            if at in parents or not base <= at < end:
                raise ValueError("invalid export trie branch")
            length, at = uleb(at)
            if length:
                exports.add(prefix)
            at += length
            if at >= end:
                raise ValueError("missing export trie child count")
            count = self.data[at]
            at += 1
            for _ in range(count):
                edge, at = self.string(at, end)
                child, at = uleb(at)
                pending.append((base + child, prefix + edge, parents | {node}))
        return exports

if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("usage: audit-swiftui.py GHOSTTY_MACHO SWIFTUI_MACHO")
    desired = MachO(sys.argv[1]).swiftui_imports()
    available = MachO(sys.argv[2]).exports()
    print(json.dumps({k: {"requested": len(names), "found": len(names & available),
                         "missing": sorted(names - available)}
                      for k, names in desired.items()}, indent=2))
