#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/../toolchain.env"
cd "$PD_LAB/catch-up/SwiftUI"
f="$PD_LAB/PureDarwin-Ghostty-Foundation-0.2"
fo="$f/build-combined"
co="$PD_LAB/combine-checkpoint/Combine"
cg="$PD_LAB/catch-up/pd-swift-cgfloat"
out="$PWD/build-recovered"
mkdir -p "$out/cache"
target=x86_64-apple-macosx13.3
clangInc="$("$CLANG" -print-resource-dir)/include"
for n in AppKitBackend ShapeBackend GestureBackend EffectBackend EffectPixels ProgressBackend DropBackend; do
    ext=m; [[ $n != EffectPixels ]] || ext=c
    "$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -fno-objc-arc -fblocks -O2 -Wall -Wextra -Werror -c "Sources/$n.$ext" -o "$out/$n.o"
done
cargs=(-target "$target" -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" -module-cache-path "$out/cache"
    -I "$PD_LAB/catch-up/uti" -I Sources -I "$out" -I "$fo" -I "$f/Sources" -I "$f/DataPort" -I "$f/AttributedPort" -I "$fo/cmark"
    -I "$co/build-darwin" -I "$co/build-source/COpenCombineHelpers" -I "$cg/Sources" -I "$cg/build-darwin"
    -Xcc -DPD_OBJECT_SWIFT_IMPORTS -Xcc -DPD_UNDO_SWIFT_IMPORTS -Xcc -DPD_ARCHIVE_SWIFT_IMPORTS
    -Xcc -isystem -Xcc "$clangInc" -swift-version 6 -O -parse-as-library)
"$SWIFTC" "${cargs[@]}" -whole-module-optimization -enable-library-evolution -module-name SwiftUI -emit-object -emit-module -emit-module-path "$out/SwiftUI.swiftmodule" -o "$out/SwiftUI.o" Sources/*.swift
"$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" -dylib \
    -install_name /System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI -compatibility_version 1.0 -current_version 1.0 \
    -o "$out/SwiftUI" "$out/SwiftUI.o" "$out"/{AppKitBackend,ShapeBackend,GestureBackend,EffectBackend,EffectPixels,ProgressBackend,DropBackend}.o \
    "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" \
    "$PD_SDKROOT/frameworks/Foundation.framework/Versions/C/Foundation" "$co/build-darwin/Combine" "$cg/build-darwin/libswiftCoreGraphics.dylib" \
    "$PD_SWIFT_LIBDIR/libswiftUniformTypeIdentifiers.dylib" -framework CoreGraphics "$PD_SDKROOT/usr/lib/libCoreFoundation.dylib" -framework AppKit -lobjc -lSystem
if [[ "${PD_TIMELINE_TEST:-0}" == 1 ]]; then
    "$SWIFTC" "${cargs[@]}" -emit-object -o "$out/timeline-fixture.o" Tests/TimelineNative.swift
    "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
        -o "$out/timeline-fixture" "$out/timeline-fixture.o" "$out/SwiftUI" "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" \
        "$PD_SDKROOT/frameworks/Foundation.framework/Versions/C/Foundation" "$cg/build-darwin/libswiftCoreGraphics.dylib" -framework AppKit -lSystem
fi
