#!/usr/bin/env python3
"""Assemble the Ghostty runtime overlay for the verified OpenMac 0.10 image."""

import argparse
import hashlib
import json
from pathlib import Path
import runpy

APPKIT = "/System/Library/Frameworks/AppKit.framework/Versions/A/AppKit"
FOUNDATION = "/System/Library/Frameworks/Foundation.framework/Versions/C/Foundation"
SWIFTUI = "/System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI"
DISPATCH = "/usr/lib/swift/libswiftDispatch.dylib"
UTI = "/usr/lib/swift/libswiftUniformTypeIdentifiers.dylib"
LEGACY_FOUNDATION = "/usr/lib/libPDFoundationLegacy.dylib"
LEGACY_UTI = "/usr/lib/swift/libPDUTIBase.dylib"

PREVIOUS = {
    APPKIT: "079a852cbef5a9da96164ec0e5e62284d02e11f0d61972780545f0dc4560383a",
    FOUNDATION: "e41dfa4e4d421acccb57d938384ae6cf1c57fef2cbe1034be0062f47e75fe5eb",
    SWIFTUI: "98d0d6626a59edfcd468d86992258e4cddd346bfa653e7032fe138a16871c07f",
    DISPATCH: "964dab80d13daa477416844ac7c4e4ff15b46f995235a2a307478ee9c42b3360",
    UTI: "8fd0da80c65c89a75290f656b25aa5fb435166c172c76b80dbf919b4316a772f",
}


def sha(data):
    return hashlib.sha256(data).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stock", type=Path, help="directory of dumped providers from OpenMac 0.10")
    parser.add_argument("recovery", type=Path, help="extracted Ghostty Runtime Recovery checkpoint")
    parser.add_argument("v09_source", type=Path)
    parser.add_argument("built", type=Path, help="output of ghostty/build.sh")
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    append = runpy.run_path(str(args.v09_source / "Sources/append-reexport.py"))["append_reexport"]
    rename = runpy.run_path(str(args.v09_source / "Sources/rename-install-name.py"))["relocated"]
    recovered = args.recovery / "built"
    payload = args.output / "payload"
    payload.mkdir(parents=True, exist_ok=False)
    manifest = []

    def install(target, data):
        filename = target.rsplit("/", 1)[-1]
        (payload / filename).write_bytes(data)
        item = {"file": filename, "target": target, "sha256": sha(data)}
        if target in PREVIOUS:
            item["previous"] = PREVIOUS[target]
        manifest.append(item)

    appkit = (args.stock / "sdk/AppKit.framework/Versions/A/AppKit").read_bytes()
    install(APPKIT, append(appkit, PREVIOUS[APPKIT], APPKIT, "/usr/lib/libPDGhosttyNib.dylib"))
    install("/usr/lib/libPDGhosttyNib.dylib", (args.built / "libPDGhosttyNib.dylib").read_bytes())

    foundation = (args.stock / "Foundation.stock").read_bytes()
    install(LEGACY_FOUNDATION, rename(foundation, PREVIOUS[FOUNDATION], FOUNDATION, LEGACY_FOUNDATION))
    wrapper = (recovered / "FoundationWithScripting-kvo04").read_bytes()
    install(FOUNDATION, append(wrapper, "daab836cee2fe2e99a736142d2161f3941c86df0ff294cd68058526b0b9bbb83",
                               FOUNDATION, "/usr/lib/libPDWeakMap.dylib"))
    install("/usr/lib/libPDScripting.dylib", (recovered / "libPDScripting.dylib").read_bytes())
    install("/usr/lib/libPDWeakMap.dylib", (args.built / "libPDWeakMap.dylib").read_bytes())

    dispatch = (args.stock / "libswiftDispatch.dylib.stock").read_bytes()
    dispatch_addition = "/usr/lib/swift/libswiftDispatchPD.dylib"
    install(DISPATCH, append(dispatch, PREVIOUS[DISPATCH], DISPATCH, dispatch_addition))
    install(dispatch_addition, (recovered / "libswiftDispatchPD.dylib").read_bytes())

    uti = (args.stock / "libswiftUniformTypeIdentifiers.dylib.stock").read_bytes()
    install(LEGACY_UTI, rename(uti, PREVIOUS[UTI], UTI, LEGACY_UTI))
    install(UTI, (recovered / "libswiftUniformTypeIdentifiers.dylib").read_bytes())
    install(SWIFTUI, (recovered / "SwiftUI-654-value-abi01").read_bytes())
    (args.output / "manifest.json").write_text(json.dumps({"format": 1, "files": manifest}, indent=2) + "\n")


if __name__ == "__main__":
    main()
