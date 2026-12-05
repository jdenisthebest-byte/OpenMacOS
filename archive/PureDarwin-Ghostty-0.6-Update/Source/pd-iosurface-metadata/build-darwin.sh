#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
o="$PWD/build-darwin"
mkdir -p "$o"
primary="$PWD/upstream/GuestIOSurface"
python3 add-reexport.py "$primary" "$o/IOSurface"
compile() { "$CLANG" -target x86_64-apple-macosx13.3 -isysroot "$PD_SDKROOT" -F "$PD_SDKROOT/System/Library/Frameworks" -O2 -Wall -Wextra -Werror "$@"; }
link() { "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" "$@" -lSystem "$PD_SDKROOT/usr/lib/libCoreFoundation.dylib"; }
compile -c Sources/SurfacePolicy.c -o "$o/meta.o"
link -dylib -install_name /usr/lib/libPDSurfaceMeta.dylib -compatibility_version 1.0 -current_version 1.0  -o "$o/libPDSurfaceMeta.dylib" "$o/meta.o" "$primary"
compile -c Tests/SurfacePolicyFixture.c -o "$o/fixture.o"
link -o "$o/fixture" "$o/fixture.o" "$o/libPDSurfaceMeta.dylib" "$primary"
