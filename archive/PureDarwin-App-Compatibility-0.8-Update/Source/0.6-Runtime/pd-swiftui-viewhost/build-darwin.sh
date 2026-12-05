#!/bin/sh
set -eu
cd "$(dirname "$0")"
: "${SWIFTC:?Host Swift compiler}" "${LD64:?Mach-O linker}" "${CLANG:?Cross compiler}" "${PD_SDKROOT:?PureDarwin sysroot}" "${PD_SWIFT_LIBDIR:?PureDarwin Swift libraries}" "${SWIFT_DARWIN_RESOURCES:?Swift 6.0.3 Darwin resources}"
out="${PD_OUTPUT:-$PWD/build-darwin}"
mkdir -p "$out/cache"
target=x86_64-apple-macosx13.3
base="$PWD/../pd-foundation-native"
f="$base/build-combined"
comb="$PWD/../pd-combine-v01/build-darwin"
mkdir -p "$out/linksdk/usr/lib/swift"
cp "$base/upstream/GuestSwiftFoundation" "$out/linksdk/usr/lib/swift/libswiftFoundation.dylib"
cp "$f/libPDFoundationBase.dylib" "$out/linksdk/usr/lib/"
installname=/System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI
"$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -fno-objc-arc -O2 -Wall -Wextra -Werror -c Sources/AppKitBackend.m -o "$out/backend.o"

compile() {
    "$SWIFTC" -target "$target" -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" -I "$PWD/Sources" -I "$out" -I "$base/Sources" -I "$base/DataPort" -I "$base/AttributedPort" -I "$f" -I "$f/cmark" \
        -I "$comb" -I "$comb/../build-source/COpenCombineHelpers" \
        -Xcc -DPD_OBJECT_SWIFT_IMPORTS -Xcc -DPD_UNDO_SWIFT_IMPORTS -Xcc -DPD_ARCHIVE_SWIFT_IMPORTS -Xcc -DPD_PUBLISHERS_SWIFT_IMPORT \
        -Xcc -isystem -Xcc "$("$CLANG" -print-resource-dir)/include" -module-cache-path "$out/cache" \
        -swift-version 6 -O -parse-as-library "$@"
}
link() {
    "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$out/linksdk" -syslibroot "$PD_SDKROOT" "$@" \
        "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" "$f/Foundation" "$comb/Combine" -lSystem
}
compile -whole-module-optimization -enable-library-evolution -module-name SwiftUI -emit-object -emit-module -emit-module-path "$out/SwiftUI.swiftmodule" \
    -o "$out/SwiftUI.o" Sources/SwiftUI.swift Sources/TextStyles.swift Sources/Representable.swift
link -dylib -install_name "$installname" -compatibility_version 1.0 -current_version 1.0 \
    -o "$out/SwiftUI" "$out/SwiftUI.o" "$out/backend.o" -framework AppKit -lobjc

compile -emit-object -o "$out/fixture.o" Tests/DarwinWindow.swift
link -o "$out/fixture" "$out/fixture.o" "$out/SwiftUI"
compile -emit-object -o "$out/styled.o" Tests/StyledWindow.swift
link -o "$out/styled-fixture" "$out/styled.o" "$out/SwiftUI"
compile -emit-object -o "$out/host.o" Tests/ViewHost.swift
link -o "$out/host-fixture" "$out/host.o" "$out/SwiftUI" -framework AppKit -lobjc
