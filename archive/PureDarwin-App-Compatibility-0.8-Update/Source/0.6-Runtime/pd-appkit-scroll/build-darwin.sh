#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
o="$PWD/build-darwin"
mkdir -p "$o"
target=x86_64-apple-macosx13.3
compile() { "$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -O2 -Wall -Wextra -Werror -fobjc-arc -fblocks "$@"; }
link() { "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" "$@" -lobjc -lSystem "$PD_SDKROOT/usr/lib/libFoundation.dylib"; }
primary="$PWD/upstream/GuestAppKitA"
python add-reexport.py "$primary" "$o/AppKit"
compile -c Sources/LiveScroll.m -o "$o/scroll.o"
extra=()
if [[ "${PD_WINDOW_TABS:-0}" == 1 ]]; then
    compile -c Sources/WindowTabs.m -o "$o/tabs.o"
    extra+=("$o/tabs.o")
fi
if [[ "${PD_CGS_WORKSPACES:-0}" == 1 ]]; then
    compile -c "$PWD/../pd-coregraphics-workspaces/Sources/WindowIdentity.m" -o "$o/window-identity.o"
    extra+=("$o/window-identity.o" "$PWD/../pd-coregraphics-gray/build-darwin/libPDGray.dylib")
fi
link -dylib -install_name /usr/lib/libPDAppKitScroll.dylib -compatibility_version 1.0 -current_version 1.0 \
    -o "$o/libPDAppKitScroll.dylib" "$o/scroll.o" "${extra[@]}" "$primary"
compile -c Tests/ScrollFixture.m -o "$o/fixture.o"
link -o "$o/fixture" "$o/fixture.o" "$primary" "$o/libPDAppKitScroll.dylib"
if [[ "${PD_WINDOW_TABS:-0}" == 1 ]]; then
    compile -c Tests/TabsFixture.m -o "$o/tabsFixture.o"
    link -o "$o/tabs-fixture" "$o/tabsFixture.o" "$primary" "$o/libPDAppKitScroll.dylib"
fi
