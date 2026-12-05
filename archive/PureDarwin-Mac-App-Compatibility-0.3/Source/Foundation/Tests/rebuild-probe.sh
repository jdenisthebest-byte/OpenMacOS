#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
out="${1:-$PWD/build-attributed}"
test="${2:-Tests/NotificationFixture.swift}"
flags=()
[[ "$test" != *KeyValue* ]] || flags+=(-I "$PWD/AttributedPort" -DPD_KVO_PORT)
"$SWIFTC" -target x86_64-apple-macosx13.3 -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" \
    -I "$PWD/Sources" -I "$PWD/DataPort" -I "$out" -I "$out/cmark" "${flags[@]}" -Xcc -isystem -Xcc "$("$CLANG" -print-resource-dir)/include" \
    -module-cache-path "$out/cache" -swift-version 6 -parse-as-library -O -DPD_DATA_PORT -DPD_ATTRIBUTED_PORT \
    -emit-object "$test" -o "$out/fixture.o"
"$LD64" -arch x86_64 -platform_version macos 13.0 13.0 -no_fixup_chains -syslibroot "$out/linksdk" -syslibroot "$PD_SDKROOT" \
   "$PD_SWIFT_LIBDIR/libswiftCore.dylib" -lSystem "$PD_SDKROOT/usr/lib/libCoreFoundation.dylib" "$PD_SDKROOT/usr/lib/libFoundation.dylib" \
   -lobjc -L"$out" -L"$out/linksdk/usr/lib/swift" -o "$out/fixture" "$out/fixture.o" "$out/Foundation" "$PD_SDKROOT/usr/lib/libicui18n.76.1.dylib"
