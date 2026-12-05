#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source ../../toolchain.env
id=/System/Library/Frameworks/AppKit.framework/Versions/A/AppKit
hook=/usr/lib/libPDGhosttyNib.dylib
stock="$PD_LAB/catch-up/guest-provider-audit-cache/e24b79722cab971c-AppKit"
"$CLANG" -target x86_64-apple-macosx13.3 -isysroot "$PD_SDKROOT" -O2 -Wall -Wextra -Werror -c PDGhosttyNib.m -o PDGhosttyNib.o
"$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
    -dylib -install_name "$hook" -o libPDGhosttyNib.dylib PDGhosttyNib.o ${PD_WINDOW_METADATA_OBJ:-} "$PD_SDKROOT/usr/lib/libFoundation.dylib" -lobjc -lSystem
python3 "$PD_LAB/PureDarwin-App-Compatibility-0.9-Update/Source/Sources/append-reexport.py" \
    "$stock" AppKit 633456d30222b1a9d31310f00d7a328b3528b9f14db85bb9e8fc123dac5bffdc "$id" "$hook"
