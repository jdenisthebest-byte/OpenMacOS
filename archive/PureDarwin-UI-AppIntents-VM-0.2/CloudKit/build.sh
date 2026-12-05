#!/bin/sh
set -eu
: "${SDKROOT:?Set SDKROOT to an extracted PureDarwin 26.5 root with dylibs}"
: "${CLANG:=clang}"
: "${LD64:=ld64.lld}"
case "$SDKROOT" in /*) ;; *) SDKROOT="$(cd "$SDKROOT" && pwd)";; esac
cd "$(dirname "$0")"
out="${1:-build}"
mkdir -p "$out/CloudKit.framework/Versions/A"
lib="$out/CloudKit.framework/Versions/A/CloudKit"
libs="$SDKROOT/usr/lib"
common="-target x86_64-apple-macos26.5 -fobjc-arc -fblocks -Wall -Wextra -Werror -O2"
name=/System/Library/Frameworks/CloudKit.framework/Versions/A/CloudKit
"$CLANG" $common -c CloudKit.m -o "$out/CloudKit.o"
"$CLANG" $common ${SMOKE_CFLAGS:-} -c Smoke.m -o "$out/cloudkit-smoke.o"
"$LD64" ${LD64_FLAGS:-} -dylib -arch x86_64 -platform_version macos 26.5 26.5 -syslibroot "$SDKROOT" -compatibility_version 1.0.0 -current_version 1.0.0 -install_name "$name" \
  -o "$lib" "$out/CloudKit.o" "$libs/libFoundation.dylib" "$libs/libobjc.A.dylib" "$libs/libSystem.B.dylib" "$libs/libCoreFoundation.dylib"
"$LD64" ${LD64_FLAGS:-} -arch x86_64 -platform_version macos 26.5 26.5 -syslibroot "$SDKROOT" \
  -o "$out/cloudkit-smoke" "$out/cloudkit-smoke.o" "$lib" "$libs/libFoundation.dylib" "$libs/libobjc.A.dylib" "$libs/libSystem.B.dylib" "$libs/libCoreFoundation.dylib"
if test "${BUILD_TRIAGER:-0}" = 1; then
  "$CLANG" $common -c Triager.m -o "$out/Triager.o"
  "$LD64" ${LD64_FLAGS:-} -arch x86_64 -platform_version macos 26.5 26.5 -syslibroot "$SDKROOT" \
    -o "$out/cloudkit-triager" "$out/Triager.o" "$lib" "$libs/libFoundation.dylib" "$libs/libobjc.A.dylib" "$libs/libSystem.B.dylib" "$libs/libCoreFoundation.dylib"
fi
