#!/bin/sh
set -eu
cd "$(dirname "$0")"
: "${SWIFTC:?Host Swift compiler}" "${LD64:?Mach-O linker}" "${CLANG:?Cross compiler}" "${PD_SDKROOT:?PureDarwin sysroot}" "${PD_SWIFT_LIBDIR:?PureDarwin Swift libraries}" "${SWIFT_DARWIN_RESOURCES:?Swift 6.0.3 Darwin resources}"
out="${PD_OUTPUT:-$PWD/build-darwin}"
mkdir -p "$out/cache"
target=x86_64-apple-macosx13.0
installname=/System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI
"$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -fno-objc-arc -O2 -Wall -Wextra -Werror -c Sources/AppKitBackend.m -o "$out/backend.o"

compile() {
    "$SWIFTC" -target "$target" -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" -I "$PWD/Sources" -I "$out" \
        -Xcc -isystem -Xcc "$("$CLANG" -print-resource-dir)/include" -module-cache-path "$out/cache" \
        -swift-version 6 -O -parse-as-library "$@"
}
link() {
    "$LD64" -arch x86_64 -platform_version macos 13.0 13.0 -no_fixup_chains -syslibroot "$PD_SDKROOT" "$@" \
        "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" -lSystem
}
compile -enable-library-evolution -module-name SwiftUI -emit-object -emit-module -emit-module-path "$out/SwiftUI.swiftmodule" \
    -o "$out/SwiftUI.o" Sources/SwiftUI.swift
link -dylib -install_name "$installname" -compatibility_version 1.0 -current_version 1.0 \
    -o "$out/SwiftUI" "$out/SwiftUI.o" "$out/backend.o" -framework AppKit -framework Foundation -lobjc

compile -emit-object -o "$out/fixture.o" Tests/DarwinWindow.swift
link -o "$out/fixture" "$out/fixture.o" "$out/SwiftUI"
