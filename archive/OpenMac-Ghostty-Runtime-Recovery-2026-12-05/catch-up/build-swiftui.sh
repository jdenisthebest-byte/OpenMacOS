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
if [[ "${PD_FIXTURES_ONLY:-0}" != 1 ]]; then
for n in AppKitBackend ShapeBackend GestureBackend EffectBackend EffectPixels ProgressBackend DropBackend TransitionBackend ImageBackend AccessibilityBackend InteractionBackend PopoverBackend ColorsControlsBackend; do
    ext=m; [[ $n != EffectPixels ]] || ext=c
    "$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -fno-objc-arc -fblocks -O2 -Wall -Wextra -Werror -c "Sources/$n.$ext" -o "$out/$n.o"
done
fi
cargs=(-target "$target" -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" -module-cache-path "$out/cache"
    -I "$PD_LAB/catch-up/uti" -I Sources -I "$out" -I "$fo" -I "$f/Sources" -I "$f/DataPort" -I "$f/AttributedPort" -I "$fo/cmark"
    -I "$co/build-darwin" -I "$co/build-source/COpenCombineHelpers" -I "$cg/Sources" -I "$cg/build-darwin"
    -Xcc -DPD_OBJECT_SWIFT_IMPORTS -Xcc -DPD_UNDO_SWIFT_IMPORTS -Xcc -DPD_ARCHIVE_SWIFT_IMPORTS
    -Xcc -isystem -Xcc "$clangInc" -swift-version 6 -O -parse-as-library)
if [[ "${PD_FIXTURES_ONLY:-0}" != 1 ]]; then
"$SWIFTC" "${cargs[@]}" -whole-module-optimization -enable-library-evolution -module-name SwiftUI -emit-object -emit-module -emit-module-path "$out/SwiftUI.swiftmodule" -o "$out/SwiftUI.o" Sources/*.swift
"$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" -dylib \
    -install_name /System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI -compatibility_version 1.0 -current_version 1.0 \
    -o "$out/SwiftUI" "$out/SwiftUI.o" "$out"/{AppKitBackend,ShapeBackend,GestureBackend,EffectBackend,EffectPixels,ProgressBackend,DropBackend,TransitionBackend,ImageBackend,AccessibilityBackend,InteractionBackend,PopoverBackend,ColorsControlsBackend}.o \
    "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" \
    "$PD_SDKROOT/frameworks/Foundation.framework/Versions/C/Foundation" "$co/build-darwin/Combine" "$cg/build-darwin/libswiftCoreGraphics.dylib" \
    "$PD_SWIFT_LIBDIR/libswiftUniformTypeIdentifiers.dylib" -framework CoreGraphics -framework CoreText "$PD_SDKROOT/usr/lib/libCoreFoundation.dylib" -framework AppKit -lobjc -lSystem
fi
if [[ "${PD_TIMELINE_TEST:-0}" == 1 ]]; then
    "$SWIFTC" "${cargs[@]}" -emit-object -o "$out/timeline-fixture.o" Tests/TimelineNative.swift
    "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
        -o "$out/timeline-fixture" "$out/timeline-fixture.o" "$out/SwiftUI" "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" \
        "$PD_SDKROOT/frameworks/Foundation.framework/Versions/C/Foundation" "$cg/build-darwin/libswiftCoreGraphics.dylib" -framework AppKit -lSystem
fi

if [[ "${PD_TRANSITION_TEST:-0}" == 1 ]]; then
    "$SWIFTC" "${cargs[@]}" -emit-object -o "$out/transition-fixture.o" Tests/TransitionNative.swift
    "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
        -o "$out/transition-fixture" "$out/transition-fixture.o" "$out/SwiftUI" "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" \
        "$PD_SDKROOT/frameworks/Foundation.framework/Versions/C/Foundation" "$cg/build-darwin/libswiftCoreGraphics.dylib" -framework AppKit -lSystem
fi
if [[ "${PD_KEYBOARD_TEST:-0}" == 1 ]]; then
    "$SWIFTC" "${cargs[@]}" -emit-object -o "$out/keyboard-fixture.o" Tests/KeyboardNative.swift
    "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
        -o "$out/keyboard-fixture" "$out/keyboard-fixture.o" "$out/SwiftUI" "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" -lSystem
fi
if [[ "${PD_RENDERER_TEST:-0}" == 1 ]]; then
    "$SWIFTC" "${cargs[@]}" -emit-object -o "$out/image-renderer-fixture.o" Tests/ImageRendererNative.swift
    "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
        -o "$out/image-renderer-fixture" "$out/image-renderer-fixture.o" "$out/SwiftUI" "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" \
        "$cg/build-darwin/libswiftCoreGraphics.dylib" -framework CoreGraphics -framework AppKit -lSystem
fi
if [[ "${PD_TEXT_LAYOUT_TEST:-0}" == 1 ]]; then
    "$SWIFTC" "${cargs[@]}" -emit-object -o "$out/text-layout-fixture.o" Tests/TextLayoutNative.swift
    "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
        -o "$out/text-layout-fixture" "$out/text-layout-fixture.o" "$out/SwiftUI" "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" -lSystem
fi
if [[ "${PD_STACK_TEST:-0}" == 1 ]]; then
    "$SWIFTC" "${cargs[@]}" -emit-object -o "$out/stack-fixture.o" Tests/StackNative.swift
    "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
        -o "$out/stack-fixture" "$out/stack-fixture.o" "$out/SwiftUI" "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" -lSystem
fi
if [[ "${PD_GRADIENT_TEST:-0}" == 1 ]]; then
    "$SWIFTC" "${cargs[@]}" -emit-object -o "$out/gradient-fixture.o" Tests/GradientNative.swift
    "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
        -o "$out/gradient-fixture" "$out/gradient-fixture.o" "$out/SwiftUI" "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" \
        "$cg/build-darwin/libswiftCoreGraphics.dylib" -framework CoreGraphics -framework AppKit -lSystem
fi
if [[ "${PD_SUBMIT_TEST:-0}" == 1 ]]; then
    "$SWIFTC" "${cargs[@]}" -emit-object -o "$out/submit-fixture.o" Tests/SubmitNative.swift
    "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
        -o "$out/submit-fixture" "$out/submit-fixture.o" "$out/SwiftUI" "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" -lSystem
fi
if [[ "${PD_AX_TEST:-0}" == 1 ]]; then
    "$SWIFTC" "${cargs[@]}" -emit-object -o "$out/accessibility-fixture.o" Tests/AccessibilityNative.swift
    "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
        -o "$out/accessibility-fixture" "$out/accessibility-fixture.o" "$out/SwiftUI" "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" -lSystem
fi
if [[ "${PD_SAFE_SCROLL_TEST:-0}" == 1 ]]; then
    "$SWIFTC" "${cargs[@]}" -emit-object -o "$out/safe-scroll-fixture.o" Tests/SafeScrollNative.swift
    "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
        -o "$out/safe-scroll-fixture" "$out/safe-scroll-fixture.o" "$out/SwiftUI" "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" -lSystem
fi
if [[ "${PD_FIXED_OVERLAY_TEST:-0}" == 1 ]]; then
    "$SWIFTC" "${cargs[@]}" -emit-object -o "$out/fixed-overlay-fixture.o" Tests/FixedOverlayNative.swift
    "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
        -o "$out/fixed-overlay-fixture" "$out/fixed-overlay-fixture.o" "$out/SwiftUI" "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" -lSystem
fi
if [[ "${PD_LINE_LOCALE_TEST:-0}" == 1 ]]; then
    "$SWIFTC" "${cargs[@]}" -emit-object -o "$out/line-locale-fixture.o" Tests/LineLocaleNative.swift
    "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
        -o "$out/line-locale-fixture" "$out/line-locale-fixture.o" "$out/SwiftUI" "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" -lSystem
fi
if [[ "${PD_GRAPH_TEST:-0}" == 1 ]]; then
    "$SWIFTC" "${cargs[@]}" -emit-object -o "$out/view-graph-fixture.o" Tests/ViewGraphNative.swift
    "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
        -o "$out/view-graph-fixture" "$out/view-graph-fixture.o" "$out/SwiftUI" "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" \
        "$cg/build-darwin/libswiftCoreGraphics.dylib" -framework AppKit -lSystem
fi
if [[ "${PD_POLICIES_TEST:-0}" == 1 ]]; then
    "$SWIFTC" "${cargs[@]}" -emit-object -o "$out/policies-fixture.o" Tests/PoliciesNative.swift
    "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
        -o "$out/policies-fixture" "$out/policies-fixture.o" "$out/SwiftUI" "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" -lSystem
fi
if [[ "${PD_FONT_APPEARANCE_TEST:-0}" == 1 ]]; then
    "$SWIFTC" "${cargs[@]}" -emit-object -o "$out/font-appearance-fixture.o" Tests/FontAppearanceNative.swift
    "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
        -o "$out/font-appearance-fixture" "$out/font-appearance-fixture.o" "$out/SwiftUI" "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" \
        "$cg/build-darwin/libswiftCoreGraphics.dylib" -framework AppKit -lSystem
fi
if [[ "${PD_STATE_POPOVER_TEST:-0}" == 1 ]]; then
    "$SWIFTC" "${cargs[@]}" -emit-object -o "$out/state-popover-fixture.o" Tests/StatePopoverABI.swift
    "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -fixup_chains -syslibroot "$PD_SDKROOT" \
       -o "$out/state-popover-fixture" "$out/state-popover-fixture.o" "$out/SwiftUI" \
       "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" -lSystem
fi
