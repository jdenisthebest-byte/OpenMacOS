#!/usr/bin/env python3
"""Compare direct Intel imports by provider with an actual Mach-O exports trie."""
import argparse
import json
import re
import subprocess

IMPORT = re.compile(r"\(undefined\).*?\s(\S+)\s+\(from ([^()]+)\)\s*$")
EXPORT = re.compile(r"^\s*0x[0-9A-Fa-f]+\s+(\S+)")


def inspect(nm, dump, binaries, provider, dylib):
    required = {}
    for binary in binaries:
        result = subprocess.run([nm, "-arch", "x86_64", "-m", "-u", binary],
                                text=True, capture_output=True, check=True)
        required[binary] = sorted({m[1] for line in result.stdout.splitlines()
                                   if (m := IMPORT.search(line)) and m[2] == provider})
    requested = set().union(*(set(x) for x in required.values()))
    if not requested:
        raise ValueError(f"no Intel imports assigned to {provider}")
    exports = set()
    if dylib:
        result = subprocess.run([dump, "--macho", "--arch=x86_64", "--exports-trie", dylib],
                                text=True, capture_output=True, check=True)
        exports = {m[1] for line in result.stdout.splitlines() if (m := EXPORT.match(line))}
        if not exports:
            raise ValueError("output lacks a readable Intel export trie")
    return {"provider": provider, "imports_by_consumer": required, "unique_import_count": len(requested),
            "candidate_checked": bool(dylib), "matched": sorted(requested & exports),
            "unmatched": sorted(requested - exports),
            "scope": "Direct Intel symbol names only. Matching names are not ABI or launch proof."}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--nm", default="llvm-nm")
    p.add_argument("--objdump", default="llvm-objdump")
    p.add_argument("--provider", required=True)
    p.add_argument("--dylib", help="experimental drop-in binary, not a source-level alternative")
    p.add_argument("consumers", nargs="+")
    a = p.parse_args()
    try:
        out = inspect(a.nm, a.objdump, a.consumers, a.provider, a.dylib)
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        p.exit(1, f"abi-gate: {error}\n")
    print(json.dumps(out, indent=2))
    return 2 if out["unmatched"] else 0


if __name__ == "__main__":
    raise SystemExit(main())
