#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out="${PD_OUTPUT:-$PWD/build-darwin}"
target=x86_64-apple-macosx13.0
mkdir -p "$out/cache"
"$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -fno-objc-arc -O2 -Wall -Wextra -Werror -c Sources/AppKitShim.m -o "$out/bridge.o"
compile() {
    "$SWIFTC" -target "$target" -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" -I "$PWD/Sources" -I "$out" \
        -Xcc -isystem -Xcc "$("$CLANG" -print-resource-dir)/include" -module-cache-path "$out/cache" \
        -swift-version 6 -O -parse-as-library "$@"
}
link() {
    "$LD64" -arch x86_64 -platform_version macos 13.0 13.0 -no_fixup_chains -syslibroot "$PD_SDKROOT" "$@" \
        "$PD_SWIFT_LIBDIR/libswiftCore.dylib" -lSystem
}
compile -enable-library-evolution -module-name AppKit -emit-object -emit-module -emit-module-path "$out/AppKit.swiftmodule" -o "$out/AppKit.o" Sources/AppKit.swift
link -dylib -install_name /usr/lib/swift/libswiftAppKit.dylib -compatibility_version 1.0 -current_version 1.0 \
    -o "$out/libswiftAppKit.dylib" "$out/AppKit.o" "$out/bridge.o" -framework AppKit -framework Foundation -lobjc
"$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -fno-objc-arc -O2 -Wall -Wextra -Werror -c Tests/AppMainProbe.m -o "$out/appmain-probe.o"
compile -emit-object -o "$out/fixture.o" Tests/NativeBridge.swift
link -o "$out/fixture" "$out/fixture.o" "$out/appmain-probe.o" "$out/libswiftAppKit.dylib" -framework AppKit -framework Foundation -lobjc
