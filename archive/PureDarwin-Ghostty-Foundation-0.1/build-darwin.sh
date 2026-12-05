#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
o="${PD_OUTPUT:-$PWD/build-darwin}"
mkdir -p "$o/cache"
target=x86_64-apple-macosx13.0
foundation=/System/Library/Frameworks/Foundation.framework/Versions/C/Foundation
python3 relocate-base.py "$PWD/upstream/GuestFoundation" "$o/libPDFoundationBase.dylib"
"$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -O2 -Wall -Wextra -Werror -fno-objc-arc -c Sources/PDFormats.m -o "$o/bridge.o"
compile() {
    "$SWIFTC" -target "$target" -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" -I "$PWD/Sources" -I "$o" \
        -Xcc -isystem -Xcc "$("$CLANG" -print-resource-dir)/include" -module-cache-path "$o/cache" \
        -swift-version 6 -O -parse-as-library "$@"
}
stockObjC="$PD_SDKROOT/usr/lib/libFoundation.dylib"
stockSwift="$PWD/upstream/GuestSwiftFoundation"
mkdir -p "$o/linksdk/usr/lib/swift"
cp "$stockSwift" "$o/linksdk/usr/lib/swift/libswiftFoundation.dylib"
link() {
   "$LD64" -arch x86_64 -platform_version macos 13.0 13.0 -no_fixup_chains -syslibroot "$o/linksdk" -syslibroot "$PD_SDKROOT" \
        "$PD_SWIFT_LIBDIR/libswiftCore.dylib" -lSystem "$PD_SDKROOT/usr/lib/libCoreFoundation.dylib" "$stockObjC" -lobjc "$@"
}
swift_sources=(Sources/Duration.swift Sources/UUID.swift)
bridge_objects=("$o/bridge.o")
extra_args=()
if [[ "${PD_DATA_PORT:-0}" == 1 ]]; then
    python3 DataPort/prepare-data.py "upstream/swift-foundation-swift-6.0.3-RELEASE/Sources/FoundationEssentials/Data" "$o/datasrc"
    "$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -O2 -Wall -Wextra -Werror -fno-objc-arc -c DataPort/CCompat.m -o "$o/databridge.o"
    bridge_objects+=("$o/databridge.o")
    swift_sources+=("$o/datasrc/"*.swift DataPort/PortableBridge.swift DataPort/JSONEncoder.swift DataPort/Measurement.swift DataPort/LocalizedResource.swift DataPort/FoundationsMore.swift DataPort/Notification.swift)
    extra_args+=(-I "$PWD/DataPort" -DNO_FILESYSTEM -DPD_DATA_PORT)
fi
compile -whole-module-optimization -enable-library-evolution -module-name Foundation -emit-object -emit-module -emit-module-path "$o/Foundation.swiftmodule" \
   -o "$o/Format.o" "${extra_args[@]}" "${swift_sources[@]}"
link -dylib -install_name "$foundation" -compatibility_version 300.0.0 -current_version 5026.5.4 -o "$o/Foundation" \
   "$o/Format.o" "${bridge_objects[@]}" "$PD_SDKROOT/usr/lib/libicui18n.76.1.dylib" \
   -reexport_library "$o/libPDFoundationBase.dylib"
compile "${extra_args[@]}" -emit-object -o "$o/fixture.o" "${PD_FIXTURE:-Tests/FormatFixture.swift}"
mkdir -p "$o/link"
cp "$stockSwift" "$o/link/libswiftFoundation.dylib"
link -L"$o" -L"$o/link" -o "$o/fixture" "$o/fixture.o" "$o/Foundation" "$PD_SDKROOT/usr/lib/libicui18n.76.1.dylib"
