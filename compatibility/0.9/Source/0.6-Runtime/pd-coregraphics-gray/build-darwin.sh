#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
o="$PWD/build-darwin"
mkdir -p "$o"
primary="$PWD/upstream/GuestCoreGraphics"
python3 add-reexport.py "$primary" "$o/CoreGraphics"
compile() { "$CLANG" -target x86_64-apple-macosx13.3 -isysroot "$PD_SDKROOT" -F "$PD_SDKROOT/System/Library/Frameworks" -O2 -Wall -Wextra -Werror "$@"; }
link() { "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" "$@" -lSystem "$PD_SDKROOT/usr/lib/libCoreFoundation.dylib"; }
compile -c Sources/GammaGray.c -o "$o/gray.o"
extra=()
if [[ "${PD_FONT_POLICY:-0}" == 1 ]]; then
    echo '3ac9bd79755249e37cf2958d3b24f8e1f9bcde87f1c36f1af1112b929d25b993  upstream/GuestOnyx2D' | sha256sum -c
    compile -fobjc-arc -c Sources/FontPolicy.m -o "$o/font-policy.o"
    extra+=("$o/font-policy.o" "$PWD/upstream/GuestOnyx2D" -lobjc)
fi
ws="$PWD/../pd-coregraphics-workspaces"
if [[ "${PD_CGS_WORKSPACES:-0}" == 1 ]]; then
    echo '40e7e641a034184b2756d176614433570af3a8d332d5ed265a3c1c1eec078569  '"$ws/upstream/GuestWindowServer" | sha256sum -c
    compile -c "$ws/Sources/WorkspaceBridge.c" -o "$o/cgs-workspace.o"
    extra+=("$o/cgs-workspace.o" "$ws/upstream/GuestWindowServer")
fi
link -dylib -install_name /usr/lib/libPDGray.dylib -compatibility_version 1.0 -current_version 1.0      -o "$o/libPDGray.dylib" "$o/gray.o" "$primary" "${extra[@]}"
compile -c Tests/GrayFixture.c -o "$o/fixture.o"
link -o "$o/fixture" "$o/fixture.o" "$o/libPDGray.dylib" "$primary"
if [[ "${PD_FONT_POLICY:-0}" == 1 ]]; then
    compile -c Tests/FontFixture.c -o "$o/font-fixture.o"
    link -o "$o/font-fixture" "$o/font-fixture.o" "$o/libPDGray.dylib" "$primary"
fi
if [[ "${PD_CGS_WORKSPACES:-0}" == 1 ]]; then
    compile -fobjc-arc -c "$ws/Tests/WorkspaceFixture.m" -o "$o/cgs-fixture.o"
    link -o "$o/cgs-fixture" "$o/cgs-fixture.o" "$o/libPDGray.dylib" "$primary" "$PWD/../pd-appkit-scroll/upstream/GuestAppKitA" -lobjc
fi
