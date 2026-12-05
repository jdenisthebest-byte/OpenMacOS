#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
o="$PWD/build-darwin"
mkdir -p "$o"
primary="$PWD/upstream/GuestApplicationServices"
python3 add-reexport.py "$primary" "$o/ApplicationServices"
compile() { "$CLANG" -target x86_64-apple-macosx13.3 -isysroot "$PD_SDKROOT" -F "$PD_SDKROOT/System/Library/Frameworks" -O2 -Wall -Wextra -Werror "$@"; }
link() { "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" "$@" -lSystem "$PD_SDKROOT/usr/lib/libCoreFoundation.dylib"; }
compile -c Sources/AccessibilityTrust.c -o "$o/ax.o"
extra=()
if [[ "${PD_DOCK_PREFS:-0}" == 1 ]]; then
    compile -c Sources/DockPreferences.c -o "$o/dock.o"
    extra+=("$o/dock.o")
fi
link -dylib -install_name /usr/lib/pdAX -compatibility_version 1.0 -current_version 1.0 -o "$o/pdAX" "$o/ax.o" "${extra[@]}"
compile -c Tests/TrustFixture.c -o "$o/test.o"
link -o "$o/fixture" "$o/test.o" "$o/pdAX"
if [[ "${PD_DOCK_PREFS:-0}" == 1 ]]; then
    compile -c Tests/DockFixture.c -o "$o/dock-test.o"
    link -o "$o/dock-fixture" "$o/dock-test.o" "$o/pdAX"
fi
