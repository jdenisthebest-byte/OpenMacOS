#!/bin/sh
# SPDX-License-Identifier: MIT
set -eu
cd "$(dirname "$0")"
: "${SWIFTC:?Host Swift compiler}" "${LD64:?Mach-O linker}" "${PD_SDKROOT:?PureDarwin sysroot}" "${PD_SWIFT_LIBDIR:?Directory containing guest libswiftCore and libswift_Concurrency}" "${SWIFT_DARWIN_RESOURCES:?Official Swift 6.0.3 Darwin resources}"
out="${PD_OUTPUT:-$PWD/build-darwin}"
mkdir -p "$out/cache"
target=x86_64-apple-macosx13.0
installname=/System/Library/Frameworks/CoreTransferable.framework/Versions/A/CoreTransferable
"$SWIFTC" -target "$target" -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" \
    -module-cache-path "$out/cache" -swift-version 6 -enable-library-evolution -O -parse-as-library \
    -module-name CoreTransferable -emit-object -emit-module -emit-module-path "$out/CoreTransferable.swiftmodule" \
    -o "$out/CoreTransferable.o" Sources/CoreTransferable.swift
"$LD64" -dylib -arch x86_64 -platform_version macos 13.0 13.0 -no_fixup_chains \
    -syslibroot "$PD_SDKROOT" -install_name "$installname" -compatibility_version 1.0 -current_version 1.0 \
    -o "$out/CoreTransferable" "$out/CoreTransferable.o" "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" -lSystem
"$SWIFTC" -target "$target" -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" \
    -I"$out" -module-cache-path "$out/cache" -swift-version 6 -parse-as-library -O -emit-object \
    -o "$out/fixture.o" Tests/LocalTransfer.swift
"$LD64" -arch x86_64 -platform_version macos 13.0 13.0 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
    -o "$out/fixture" "$out/fixture.o" "$out/CoreTransferable" "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" -lSystem
