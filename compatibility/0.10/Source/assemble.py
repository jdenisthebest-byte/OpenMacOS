#!/usr/bin/env python3
"""Generate the OpenMac runtime overlay from the matching OpenMac 0.9 libraries."""

import argparse
import hashlib
import json
from pathlib import Path
import runpy
import shutil

REEXPORTS = (
    (
        "AppKit-A",
        "/System/Library/Frameworks/AppKit.framework/Versions/A/AppKit",
        "633456d30222b1a9d31310f00d7a328b3528b9f14db85bb9e8fc123dac5bffdc",
        ("libOpenMacAppKit.dylib",),
    ),
    (
        "libFoundation.dylib",
        "/usr/lib/libFoundation.dylib",
        "18977fd311e9263b5c74ee69301a4b70d27244205cfd41fe76480a5492506b0a",
        ("libOpenMacFoundation.dylib",),
    ),
    (
        "CoreVideo",
        "/System/Library/Frameworks/CoreVideo.framework/Versions/A/CoreVideo",
        "6626d661d5ba132f8482ac29897da0f9ba6e6a7d4b17d4c6e8d36d31b81e5d38",
        ("libOpenMacCoreVideo.dylib",),
    ),
    (
        "libSystem.B.dylib",
        "/usr/lib/libSystem.B.dylib",
        "a77312191c3b613362cfee3575bf8519f2bf382a6238956d79a485acabd82213",
        ("libOpenMacSystem.dylib",),
    ),
    (
        "libSecurityBase.dylib",
        "/usr/lib/libSecurityBase.dylib",
        "97a7d9dacb01c2e04319afce018d2557263f156b234dbc72c3109bda9ba3e960",
        ("libOpenMacKeychain.dylib",),
    ),
    (
        "CoreServices",
        "/System/Library/Frameworks/CoreServices.framework/Versions/A/CoreServices",
        "255c8f7ffe676f9852b38c6838c0319b56a3c8c0f3ac2e6dd7b3a4a580ae61c5",
        ("libOpenMacCoreMath.dylib",),
    ),
)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sdk", type=Path)
    parser.add_argument("reexport_tool", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--network", type=Path, help="add the compiled Darwin network tools")
    args = parser.parse_args()
    reexport = runpy.run_path(str(args.reexport_tool))["append_reexport"]
    files = []
    for name, target, before, libraries in REEXPORTS:
        path = args.output / "payload"
        new = (args.sdk / name).read_bytes()
        expected = before
        for library in libraries:
            new = reexport(new, expected, target, f"/usr/lib/{library}")
            expected = hashlib.sha256(new).hexdigest()
            files.append({"file": library, "target": f"/usr/lib/{library}",
                          "sha256": hashlib.sha256((path / library).read_bytes()).hexdigest()})
        (path / name).write_bytes(new)
        files.append({"file": name, "target": target, "previous": before, "sha256": expected})
    if args.network is not None:
        for name in ("ping", "arp", "ifconfig", "netstat", "route"):
            binary = args.network / name
            copy = args.output / "payload" / name
            shutil.copyfile(binary, copy)
            target = f"/usr/bin/{name}" if name == "ping" else f"/usr/sbin/{name}"
            files.append({"file": name, "target": target, "sha256": hashlib.sha256(copy.read_bytes()).hexdigest()})
    (args.output / "manifest.json").write_text(json.dumps({"format": 1, "files": files}, indent=2) + "\n")


if __name__ == "__main__":
    main()
