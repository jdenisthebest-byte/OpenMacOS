#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
o="$PWD/build-darwin"
base="$PWD/../pd-foundation-native"
f="$base/build-combined"
comb="$PWD/../pd-combine-v01/build-darwin"
uti="$PWD/../pd-swift-uttype"
target=x86_64-apple-macosx13.3
mkdir -p "$o/cache" "$o/linksdk/usr/lib/swift"
cp "$base/upstream/GuestSwiftFoundation" "$o/linksdk/usr/lib/swift/libswiftFoundation.dylib"
cp "$f/libPDFoundationBase.dylib" "$o/linksdk/usr/lib/"
compile() {
    "$SWIFTC" -target "$target" -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" \
        -I "$PWD/Sources" -I "$o" -I "$base/Sources" -I "$base/DataPort" -I "$base/AttributedPort" -I "$f" -I "$f/cmark" \
        -I "$uti/build-darwin" -I "$uti/Sources" -I "$comb" -I "$comb/../build-source/COpenCombineHelpers" \
        -Xcc -isystem -Xcc "$("$CLANG" -print-resource-dir)/include" \
        -Xcc -DPD_OBJECT_SWIFT_IMPORTS -Xcc -DPD_UNDO_SWIFT_IMPORTS -Xcc -DPD_ARCHIVE_SWIFT_IMPORTS -Xcc -DPD_PUBLISHERS_SWIFT_IMPORT \
        -module-cache-path "$o/cache" -swift-version 6 -O -parse-as-library "$@"
}
link() {
    "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$o/linksdk" -syslibroot "$PD_SDKROOT" \
        "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" -lSystem -lobjc \
        "$f/Foundation" "$comb/Combine" "$uti/build-darwin/libswiftUniformTypeIdentifiers.dylib" "$uti/guest/UniformTypeIdentifiers" "$@"
}
compile -enable-library-evolution -module-name CoreTransferable -emit-object -emit-module \
    -emit-module-path "$o/CoreTransferable.swiftmodule" -o "$o/CoreTransferable.o" Sources/CoreTransferable.swift
link -dylib -install_name /System/Library/Frameworks/CoreTransferable.framework/Versions/A/CoreTransferable \
    -compatibility_version 1.0 -current_version 1.0 -o "$o/CoreTransferable" "$o/CoreTransferable.o"
compile -emit-object -o "$o/fixture.o" Tests/LocalTransfer.swift
link -o "$o/fixture" "$o/fixture.o" "$o/CoreTransferable"
compile -emit-object -o "$o/native.o" Tests/NativeItem.swift
link -o "$o/native-fixture" "$o/native.o" "$o/CoreTransferable"
