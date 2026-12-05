#!/bin/sh
# SPDX-License-Identifier: MIT
set -eu
cd "$(dirname "$0")"
: "${SWIFTC:?Path to Swift 6.0.3 compiler (host executable)}"
: "${SWIFT_DARWIN_RESOURCES:?Path to usr/lib/swift from the official Swift 6.0.3 macOS toolchain}"
: "${PD_SDKROOT:?Path to matching PureDarwin SDK/sysroot}"
: "${PD_SWIFT_CORE:?Path to libswiftCore.dylib extracted from that PureDarwin build}"
: "${PD_SWIFT_CONCURRENCY:?Path to libswift_Concurrency.dylib from that PureDarwin build}"
: "${LD64:?Path to Mach-O lld}"
out="${PD_OUTPUT:-$PWD/build-darwin}"
mkdir -p "$out/cache"
target=x86_64-apple-macosx13.0
installname=/System/Library/Frameworks/AppIntents.framework/Versions/A/AppIntents
"$SWIFTC" -target "$target" -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" \
    -module-cache-path "$out/cache" -swift-version 6 -enable-library-evolution -O -parse-as-library \
    -module-name AppIntents -emit-object -emit-module -emit-module-path "$out/AppIntents.swiftmodule" \
    -o "$out/AppIntents.o" Sources/AppIntents.swift
"$LD64" -dylib -arch x86_64 -platform_version macos 13.0 13.0 -no_fixup_chains \
    -syslibroot "$PD_SDKROOT" -install_name "$installname" -compatibility_version 1.0 -current_version 1.0 \
    -o "$out/AppIntents" "$out/AppIntents.o" "$PD_SWIFT_CORE" "$PD_SWIFT_CONCURRENCY" -lSystem
"$SWIFTC" -target "$target" -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" \
    -I"$out" -module-cache-path "$out/cache" -swift-version 6 -O -emit-object \
    -o "$out/probe.o" Tests/TypedResult.swift
"$LD64" -arch x86_64 -platform_version macos 13.0 13.0 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
    -o "$out/probe" "$out/probe.o" "$out/AppIntents" "$PD_SWIFT_CORE" "$PD_SWIFT_CONCURRENCY" -lSystem
"$SWIFTC" -target "$target" -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" \
    -I"$out" -module-cache-path "$out/cache" -swift-version 6 -parse-as-library -O -emit-object \
    -o "$out/expanded.o" Tests/Expanded.swift
"$LD64" -arch x86_64 -platform_version macos 13.0 13.0 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
    -o "$out/expanded" "$out/expanded.o" "$out/AppIntents" "$PD_SWIFT_CORE" "$PD_SWIFT_CONCURRENCY" -lSystem
