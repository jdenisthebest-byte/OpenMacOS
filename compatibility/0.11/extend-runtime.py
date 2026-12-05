#!/usr/bin/env python3
"""Add the verified compatibility providers to the Ghostty runtime overlay."""

import argparse
import hashlib
import json
from pathlib import Path
import runpy
import shutil

from ghostty.edge_insets import repair_edge_insets


APPKIT = "/System/Library/Frameworks/AppKit.framework/Versions/A/AppKit"
SWIFTUI = "/System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI"
ADDITIONS = (
    "/usr/lib/libsandbox.1.dylib",
    "/usr/lib/libPDFirefoxAppKit.dylib",
    "/usr/bin/login",
    *(f"/System/Library/Frameworks/{name}.framework/Versions/A/{name}"
      for name in ["Quartz", "PDFKit", "AVFAudio", "OpenDirectory"]),
)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ghostty", type=Path)
    parser.add_argument("additions", type=Path)
    parser.add_argument("v09_source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    append = runpy.run_path(str(args.v09_source / "Sources/append-reexport.py"))["append_reexport"]
    shutil.copytree(args.ghostty, args.output)
    manifest_path = args.output / "manifest.json"
    manifest = json.loads(manifest_path.read_text())
    appkit = next(entry for entry in manifest["files"] if entry["target"] == APPKIT)
    payload = args.output / "payload"
    provider = payload / appkit["file"]
    data = append(provider.read_bytes(), appkit["sha256"], APPKIT, "/usr/lib/libPDFirefoxAppKit.dylib")
    provider.write_bytes(data)
    appkit["sha256"] = hashlib.sha256(data).hexdigest()
    swiftui = next(entry for entry in manifest["files"] if entry["target"] == SWIFTUI)
    provider = payload / swiftui["file"]
    data = repair_edge_insets(provider.read_bytes())
    provider.write_bytes(data)
    swiftui["sha256"] = hashlib.sha256(data).hexdigest()
    for destination in ADDITIONS:
        name = destination.rsplit("/", 1)[-1]
        data = (args.additions / name).read_bytes()
        (payload / name).write_bytes(data)
        manifest["files"].append(dict(file=name, target=destination, sha256=hashlib.sha256(data).hexdigest()))
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n")


if __name__ == "__main__":
    main()
