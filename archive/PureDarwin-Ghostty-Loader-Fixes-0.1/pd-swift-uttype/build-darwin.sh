#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out="${PD_OUTPUT:-$PWD/build-darwin}"
target=x86_64-apple-macosx13.0
guestuti="${PD_GUEST_UTTYPE_FRAMEWORK:-$PWD/guest/UniformTypeIdentifiers}"
mkdir -p "$out/cache"
"$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -fno-objc-arc -O2 -Wall -Wextra -Werror -c Sources/PDUTypeBridge.m -o "$out/bridge.o"
compile() {
    "$SWIFTC" -target "$target" -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" -I "$PWD/Sources" -I "$out" \
       -Xcc -isystem -Xcc "$("$CLANG" -print-resource-dir)/include" -module-cache-path "$out/cache" \
       -swift-version 6 -O -parse-as-library "$@"
}
link() {
    "$LD64" -arch x86_64 -platform_version macos 13.0 13.0 -no_fixup_chains -syslibroot "$PD_SDKROOT" "$@" \
        "$PD_SWIFT_LIBDIR/libswiftCore.dylib" -lSystem
}
compile -enable-library-evolution -module-name UniformTypeIdentifiers -emit-object -emit-module \
    -emit-module-path "$out/UniformTypeIdentifiers.swiftmodule" -o "$out/UTType.o" Sources/UTType.swift
link -dylib -install_name /usr/lib/swift/libswiftUniformTypeIdentifiers.dylib -compatibility_version 1.0 -current_version 1.0 \
    -o "$out/libswiftUniformTypeIdentifiers.dylib" "$out/UTType.o" "$out/bridge.o" "$guestuti" -framework Foundation -lobjc
compile -emit-object -o "$out/fixture.o" Tests/UTType.swift
link -o "$out/fixture" "$out/fixture.o" "$out/libswiftUniformTypeIdentifiers.dylib" "$guestuti"
