#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
: "${SWIFTC:?Host Swift compiler}" "${CLANG:?Host clang}" "${LD64:?Mach-O linker}" "${PD_SDKROOT:?PureDarwin sysroot}" "${PD_SWIFT_LIBDIR:?Directory containing guest libswiftCore and libswift_Concurrency}" "${SWIFT_DARWIN_RESOURCES:?Official Swift 6.0.3 Darwin resources}"
P="$PWD/build-source"; D="$PWD/build-darwin"
mkdir -p "$D/cache"
python3 Port/prepare.py OpenCombine-0.14.0 "$P"
clangBuiltins=$("$CLANG" -print-resource-dir)/include
"$CLANG" --target=x86_64-apple-macos13 -isysroot "$PD_SDKROOT" -std=c11 -D_DARWIN_C_SOURCE -O2 -I"$P/COpenCombineHelpers" -c Port/PDPthreadHelpers.c -o "$D/helpers.o"
mapfile -t swift < <(find "$P/Swift" -name '*.swift' -type f | sort)
target=(-target x86_64-apple-macosx13.0 -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" -module-cache-path "$D/cache" "-I$P/COpenCombineHelpers" -Xcc -isystem -Xcc "$clangBuiltins")
"$SWIFTC" "${target[@]}" -swift-version 5 -enable-library-evolution -O -whole-module-optimization -parse-as-library -module-name Combine -emit-object -emit-module -emit-module-path "$D/Combine.swiftmodule" -o "$D/Combine.o" "${swift[@]}"
link=(-arch x86_64 -platform_version macos 13.0 13.0 -no_fixup_chains -syslibroot "$PD_SDKROOT")
libs=("$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" -lSystem)
"$LD64" -dylib "${link[@]}" -install_name /System/Library/Frameworks/Combine.framework/Versions/A/Combine -compatibility_version 1.0 -current_version 1.0 -o "$D/Combine" "$D/Combine.o" "$D/helpers.o" "${libs[@]}"
if test -f Tests/Pipeline.swift; then
 "$SWIFTC" "${target[@]}" -I"$D" -swift-version 5 -parse-as-library -O -emit-object -o "$D/pipeline.o" Tests/Pipeline.swift
 "$LD64" "${link[@]}" -o "$D/pipeline" "$D/pipeline.o" "$D/Combine" "${libs[@]}"
fi
