#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out="${PD_OUTPUT:-$PWD/build-darwin}"
target=x86_64-apple-macosx13.0
mkdir -p "$out/cache"
compile() {
    "$SWIFTC" -target "$target" -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" -I "$PWD/Sources" -I "$out" \
        -Xcc -isystem -Xcc "$("$CLANG" -print-resource-dir)/include" -module-cache-path "$out/cache" \
        -swift-version 6 -O -parse-as-library "$@"
}
link() {
    "$LD64" -arch x86_64 -platform_version macos 13.0 13.0 -no_fixup_chains -syslibroot "$PD_SDKROOT" "$@" \
        "$PD_SWIFT_LIBDIR/libswiftCore.dylib" -lSystem
}
compile -enable-library-evolution -module-name CoreGraphics -emit-object -emit-module -emit-module-path "$out/CoreGraphics.swiftmodule" -o "$out/CoreGraphics.o" Sources/CoreGraphics.swift
link -dylib -install_name /usr/lib/swift/libswiftCoreGraphics.dylib -compatibility_version 1.0 -current_version 1.0 \
    -o "$out/libswiftCoreGraphics.dylib" "$out/CoreGraphics.o" -framework CoreGraphics -lobjc
compile -emit-object -o "$out/fixture.o" Tests/CoreGraphics.swift
link -o "$out/fixture" "$out/fixture.o" "$out/libswiftCoreGraphics.dylib" -framework CoreGraphics -lobjc
python3 add-reexport.py upstream/GuestSwiftCoreFoundation "$out/libswiftCoreFoundation.dylib"
