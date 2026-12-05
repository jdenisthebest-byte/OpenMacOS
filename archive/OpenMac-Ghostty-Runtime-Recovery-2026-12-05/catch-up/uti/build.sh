#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source ../../toolchain.env
d="$PWD"
f="$PD_LAB/PureDarwin-Ghostty-Foundation-0.2"
t=x86_64-apple-macosx13.3
stock="$PD_SWIFT_LIBDIR/libswiftUniformTypeIdentifiers.dylib"
installed=/usr/lib/swift/libswiftUniformTypeIdentifiers.dylib
legacy=/usr/lib/swift/libPDUTIBase.dylib
mkdir -p "$d/sdk-overlay/usr/lib/swift"
ln -snf "$d/foundation/libPDFoundationLegacy.dylib" "$d/sdk-overlay/usr/lib/libPDFoundationLegacy.dylib"
ln -snf "$d/../scripting/libPDScripting.dylib" "$d/sdk-overlay/usr/lib/libPDScripting.dylib"
ln -snf "$d/libPDUTIBase.dylib" "$d/sdk-overlay/usr/lib/swift/libPDUTIBase.dylib"
ld=(-arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -headerpad 0x400 -syslibroot "$d/sdk-overlay" -syslibroot "$PD_SDKROOT")
swift=(-target "$t" -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" -module-cache-path swift-cache -swift-version 6 -O)
incs=(-I "$f/Sources" -I "$f/DataPort" -I "$f/AttributedPort" -I foundation -I foundation/cmark -I fixture-headers -I compiler-interface
    -Xcc -DPD_OBJECT_SWIFT_IMPORTS -Xcc -DPD_UNDO_SWIFT_IMPORTS -Xcc -DPD_ARCHIVE_SWIFT_IMPORTS
    -Xcc -isystem -Xcc "$("$CLANG" -print-resource-dir)/include")
mkdir -p compiler-interface
"$SWIFTC" "${swift[@]}" -emit-module -enable-library-evolution -module-name UniformTypeIdentifiers     -emit-module-path compiler-interface/UniformTypeIdentifiers.swiftmodule UTType.compile-only.swift
"$SWIFTC" "${swift[@]}" "${incs[@]}" -enable-library-evolution -module-name PDContentTypeOverlay     -emit-object -emit-module -emit-module-path compiler-interface/PDContentTypeOverlay.swiftmodule -o ContentTypeProvider.o ContentTypeProvider.swift
p="$PD_LAB/PureDarwin-App-Compatibility-0.9-Update/Source/Sources"
python3 "$p/rename-install-name.py" "$stock" libPDUTIBase.dylib 8fd0da80c65c89a75290f656b25aa5fb435166c172c76b80dbf919b4316a772f "$installed" "$legacy"
"$LD64" "${ld[@]}" -dylib -install_name "$installed" -o libswiftUniformTypeIdentifiers-no-reexport.dylib ContentTypeProvider.o \
    -alias '_$s10Foundation17URLResourceValuesV20PDContentTypeOverlayE017pdResolvedContentE007UniformE11Identifiers6UTTypeVSgvg' \
           '_$s10Foundation17URLResourceValuesV22UniformTypeIdentifiersE07contentE0AD6UTTypeVSgvg' \
    "$d/libPDUTIBase.dylib" foundation/FoundationWithScripting "$PD_SWIFT_LIBDIR/libswiftCore.dylib" -lobjc -lSystem
python3 "$p/append-reexport.py" libswiftUniformTypeIdentifiers-no-reexport.dylib libswiftUniformTypeIdentifiers.dylib "$(sha256sum libswiftUniformTypeIdentifiers-no-reexport.dylib|cut -d' ' -f1)" "$installed" "$legacy"
"$SWIFTC" "${swift[@]}" "${incs[@]}" -emit-object -o ContentTypeFixture.o ContentTypeFixture.swift
"$LD64" "${ld[@]}" -o content-type-fixture ContentTypeFixture.o libswiftUniformTypeIdentifiers.dylib     foundation/FoundationWithScripting "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SDKROOT/usr/lib/libFoundation.dylib" -lobjc -lSystem
