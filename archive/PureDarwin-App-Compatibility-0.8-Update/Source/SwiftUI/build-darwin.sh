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
cg="$PWD/../pd-swift-cgfloat"
mkdir -p "$out/linksdk/usr/lib/swift"
cp "$base/upstream/GuestSwiftFoundation" "$out/linksdk/usr/lib/swift/libswiftFoundation.dylib"
cp "$f/libPDFoundationBase.dylib" "$out/linksdk/usr/lib/"
installname=/System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI
"$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -fno-objc-arc -O2 -Wall -Wextra -Werror -c Sources/AppKitBackend.m -o "$out/backend.o"
"$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -fno-objc-arc -fblocks -O2 -c Sources/ShapeBackend.m -o "$out/shape.o"
"$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -fno-objc-arc -fblocks -O2 -c Sources/GestureBackend.m -o "$out/gesture.o"

compile() {
    "$SWIFTC" -target "$target" -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" -I "$PWD/Sources" -I "$out" -I "$base/Sources" -I "$base/DataPort" -I "$base/AttributedPort" -I "$f" -I "$f/cmark" \
        -I "$comb" -I "$comb/../build-source/COpenCombineHelpers" -I "$cg/Sources" -I "$cg/build-darwin" \
        -Xcc -DPD_OBJECT_SWIFT_IMPORTS -Xcc -DPD_UNDO_SWIFT_IMPORTS -Xcc -DPD_ARCHIVE_SWIFT_IMPORTS -Xcc -DPD_PUBLISHERS_SWIFT_IMPORT \
        -Xcc -isystem -Xcc "$("$CLANG" -print-resource-dir)/include" -module-cache-path "$out/cache" \
        -swift-version 6 -O -parse-as-library "$@"
}
link() {
    "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$out/linksdk" -syslibroot "$PD_SDKROOT" "$@" \
        "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib" "$f/Foundation" "$comb/Combine" "$cg/build-darwin/libswiftCoreGraphics.dylib" -lSystem
}
compile -whole-module-optimization -enable-library-evolution -module-name SwiftUI -emit-object -emit-module -emit-module-path "$out/SwiftUI.swiftmodule" \
    -o "$out/SwiftUI.o" Sources/SwiftUI.swift Sources/TextStyles.swift Sources/Representable.swift Sources/ButtonStyle.swift Sources/Focus.swift Sources/ViewScopes.swift Sources/Observable.swift Sources/HostingView.swift Sources/Geometry.swift Sources/ScrollView.swift Sources/TextEditor.swift Sources/Shapes.swift Sources/Gestures.swift Sources/Transaction.swift
link -dylib -install_name "$installname" -compatibility_version 1.0 -current_version 1.0 \
    -o "$out/SwiftUI" "$out/SwiftUI.o" "$out/backend.o" "$out/shape.o" "$out/gesture.o" -framework AppKit -lobjc

compile -emit-object -o "$out/fixture.o" Tests/DarwinWindow.swift
link -o "$out/fixture" "$out/fixture.o" "$out/SwiftUI"
compile -emit-object -o "$out/styled.o" Tests/StyledWindow.swift
link -o "$out/styled-fixture" "$out/styled.o" "$out/SwiftUI"
compile -emit-object -o "$out/host.o" Tests/ViewHost.swift
link -o "$out/host-fixture" "$out/host.o" "$out/SwiftUI" -framework AppKit -lobjc
compile -emit-object -o "$out/buttons.o" Tests/Buttons.swift
link -o "$out/buttons-fixture" "$out/buttons.o" "$out/SwiftUI"
compile -emit-object -o "$out/focus.o" Tests/FocusFixture.swift
link -o "$out/focus-fixture" "$out/focus.o" "$out/SwiftUI" -framework AppKit -lobjc
compile -emit-object -o "$out/scopes.o" Tests/ScopesFixture.swift
link -o "$out/scopes-fixture" "$out/scopes.o" "$out/SwiftUI" -framework AppKit -lobjc
compile -emit-object -o "$out/observable.o" Tests/ObservableFixture.swift
link -o "$out/observable-fixture" "$out/observable.o" "$out/SwiftUI" -framework AppKit -lobjc
compile -emit-object -o "$out/hosting.o" Tests/HostingFixture.swift
link -o "$out/hosting-fixture" "$out/hosting.o" "$out/SwiftUI" -framework AppKit -lobjc
compile -emit-object -o "$out/layout.o" Tests/LayoutFixture.swift
link -o "$out/layout-fixture" "$out/layout.o" "$out/SwiftUI" -framework AppKit -lobjc
compile -emit-object -o "$out/scroll.o" Tests/ScrollFixture.swift
link -o "$out/scroll-fixture" "$out/scroll.o" "$out/SwiftUI" -framework AppKit -lobjc
compile -emit-object -o "$out/editor.o" Tests/EditorFixture.swift
link -o "$out/editor-fixture" "$out/editor.o" "$out/SwiftUI" -framework AppKit -lobjc
