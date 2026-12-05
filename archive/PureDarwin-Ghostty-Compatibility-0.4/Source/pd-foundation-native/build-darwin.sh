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
if [[ "${PD_GEOMETRY_PORT:-0}" == 1 ]]; then
    "$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -F "$PD_SDKROOT/System/Library/Frameworks" -O2 -Wall -Wextra -Werror \
        -c Sources/PDGeometry.c -o "$o/geometry.o"
    bridge_objects+=("$o/geometry.o")
fi
if [[ "${PD_ITEM_PROVIDER:-0}" == 1 ]]; then
    "$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -O2 -Wall -Wextra -Werror \
        -fobjc-arc -fblocks -c Port/PDItemProvider.m -o "$o/itemprovider.o"
    bridge_objects+=("$o/itemprovider.o")
fi
extra_args=()
provider_link_args=()
fixture_link_args=()
if [[ "${PD_DATA_PORT:-0}" == 1 ]]; then
    python3 DataPort/prepare-data.py "upstream/swift-foundation-swift-6.0.3-RELEASE/Sources/FoundationEssentials/Data" "$o/datasrc"
    "$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -O2 -Wall -Wextra -Werror -fno-objc-arc -c DataPort/CCompat.m -o "$o/databridge.o"
    bridge_objects+=("$o/databridge.o")
    swift_sources+=("$o/datasrc/"*.swift DataPort/PortableBridge.swift DataPort/JSONEncoder.swift DataPort/Measurement.swift DataPort/LocalizedResource.swift DataPort/FoundationsMore.swift DataPort/Notification.swift)
    extra_args+=(-I "$PWD/DataPort" -DNO_FILESYSTEM -DPD_DATA_PORT)
fi
if [[ "${PD_ATTRIBUTED_PORT:-0}" == 1 ]]; then
    target=x86_64-apple-macosx13.3
    [[ -f "$o/collections.o" ]] || AttributedPort/build-collections.sh "$o"
    python3 AttributedPort/prepare.py upstream/swift-foundation-swift-6.0.3-RELEASE/Sources/FoundationEssentials "$o/attributedsrc"
    [[ -f "$o/cmark/xml.o" ]] || AttributedPort/build-cmark.sh "$o"
    swift_sources+=("$o/attributedsrc/"*.swift AttributedPort/Adaptation.swift AttributedPort/Markdown.swift AttributedPort/ResourceValues.swift AttributedPort/DateFormatting.swift)
    bridge_objects+=("$o/collections.o" "$o/cmark/"*.o)
    extra_args+=(-DPD_ATTRIBUTED_PORT -I "$o/cmark" -package-name PureDarwinFoundation
        -enable-experimental-feature 'AvailabilityMacro=FoundationPreview 0.1:macOS 13.0'
        -enable-experimental-feature 'AvailabilityMacro=FoundationPreview 0.2:macOS 13.0'
        -enable-experimental-feature 'AvailabilityMacro=FoundationPreview 0.3:macOS 13.0'
        -enable-experimental-feature 'AvailabilityMacro=FoundationPreview 0.4:macOS 13.0')
fi
if [[ "${PD_KVO_PORT:-0}" == 1 ]]; then
    "$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -O2 -Wall -Wextra -Werror -fno-objc-arc -fblocks \
        -c AttributedPort/PDKVO.m -o "$o/kvobridge.o"
    bridge_objects+=("$o/kvobridge.o")
    swift_sources+=(AttributedPort/KeyValue.swift)
    extra_args+=(-I "$PWD/AttributedPort" -DPD_KVO_PORT)
fi
if [[ "${PD_ERROR_PORT:-0}" == 1 ]]; then
    swift_sources+=(AttributedPort/ErrorBridge.swift)
    extra_args+=(-DPD_ERROR_PORT)
fi
if [[ "${PD_STRING_PORT:-0}" == 1 ]]; then
    swift_sources+=(AttributedPort/StringBridge.swift)
    extra_args+=(-DPD_STRING_PORT)
fi
if [[ "${PD_OBJECT_PORT:-0}" == 1 ]]; then
    swift_sources+=(AttributedPort/ObjectBridge.swift)
    extra_args+=(-DPD_OBJECT_PORT -Xcc -DPD_OBJECT_SWIFT_IMPORTS)
fi
if [[ "${PD_UNDO_PORT:-0}" == 1 ]]; then
    "$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -O2 -Wall -Wextra -Werror -fno-objc-arc -fblocks \
        -c AttributedPort/PDUndo.m -o "$o/undobridge.o"
    bridge_objects+=("$o/undobridge.o")
    swift_sources+=(AttributedPort/UndoBridge.swift)
    extra_args+=(-DPD_UNDO_PORT -Xcc -DPD_UNDO_SWIFT_IMPORTS)
fi
if [[ "${PD_ARCHIVE_PORT:-0}" == 1 ]]; then
    "$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -O2 -Wall -Wextra -Werror -fno-objc-arc \
        -c AttributedPort/PDCoding.m -o "$o/codingbridge.o"
    python3 AttributedPort/prepare-plist.py upstream/swift-foundation-swift-6.0.3-RELEASE/Sources/FoundationEssentials "$o/plistsrc"
    bridge_objects+=("$o/codingbridge.o")
    swift_sources+=("$o/plistsrc/"*.swift AttributedPort/PlistAdaptation.swift AttributedPort/PlistUtilities.swift AttributedPort/CodingBridge.swift)
    extra_args+=(-DPD_ARCHIVE_PORT -Xcc -DPD_ARCHIVE_SWIFT_IMPORTS)
fi
if [[ "${PD_SECURE_PORT:-0}" == 1 ]]; then
    "$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -O2 -Wall -Wextra -Werror -fno-objc-arc \
        -c AttributedPort/PDSecureCoding.m -o "$o/securecoding.o"
    bridge_objects+=("$o/securecoding.o")
    swift_sources+=(AttributedPort/SecureCoding.swift)
    extra_args+=(-DPD_SECURE_PORT)
fi
if [[ "${PD_PUBLISHERS_PORT:-0}" == 1 ]]; then
    comb="${PD_COMBINE_ROOT:-$PWD/../pd-combine-v01/build-darwin}"
    "$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -F "$PD_SDKROOT/System/Library/Frameworks" \
        -O2 -Wall -Wextra -Werror -fblocks -fno-objc-arc -c Port/Publishers.m -o "$o/publisherbridge.o"
    bridge_objects+=("$o/publisherbridge.o")
    swift_sources+=(Port/Publishers.swift)
    extra_args+=(-DPD_PUBLISHERS_PORT -Xcc -DPD_PUBLISHERS_SWIFT_IMPORT
        -I "$comb" -I "$comb/../build-source/COpenCombineHelpers")
    provider_link_args+=("$comb/Combine")
    fixture_link_args+=("$comb/Combine")
fi
if [[ "${PD_RELINK_ONLY:-0}" != 1 ]]; then
compile -whole-module-optimization -enable-library-evolution -module-name Foundation -emit-object -emit-module -emit-module-path "$o/Foundation.swiftmodule" \
   -o "$o/Format.o" "${extra_args[@]}" "${swift_sources[@]}"
fi
if [[ "${PD_URL_ABI:-0}" == 1 ]]; then
    # Both entries carry the same Swift calling signature and readonly Set.
    # Their spelling differs because this overlay owns the NSURLResourceKey Hashable witness.
    provider_link_args+=(-alias
        '_$s10Foundation3URLV14resourceValues7forKeysAA011URLResourceD0VShySo16NSURLResourceKeyaAISHAAyHCg_G_tKF'
        '_$s10Foundation3URLV14resourceValues7forKeysAA011URLResourceD0VShySo16NSURLResourceKeyaG_tKF')
fi
link "${provider_link_args[@]}" -dylib -install_name "$foundation" -compatibility_version 300.0.0 -current_version 5026.5.4 -o "$o/Foundation" \
   "$o/Format.o" "${bridge_objects[@]}" "$PD_SDKROOT/usr/lib/libicui18n.76.1.dylib" \
   -reexport_library "$o/libPDFoundationBase.dylib"
compile "${extra_args[@]}" -emit-object -o "$o/fixture.o" "${PD_FIXTURE:-Tests/FormatFixture.swift}"
mkdir -p "$o/link"
cp "$stockSwift" "$o/link/libswiftFoundation.dylib"
fixture_objects=()
if [[ "${PD_SECURE_PORT:-0}" == 1 ]]; then
    "$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -O2 -Wall -Wextra -Werror -fno-objc-arc -c Tests/SecureFixture.m -o "$o/securefixture.o"
    fixture_objects+=("$o/securefixture.o")
fi
link -L"$o" -L"$o/link" -o "$o/fixture" "${fixture_link_args[@]}" "${fixture_objects[@]}" "$o/fixture.o" "$o/Foundation" "$PD_SDKROOT/usr/lib/libicui18n.76.1.dylib"
