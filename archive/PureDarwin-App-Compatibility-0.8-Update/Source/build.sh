#!/bin/bash
set -euo pipefail
if [[ $# != 5 ]]; then
    echo "Usage: $0 ZIG LD64 SDK BZIP2_1_0_8_SOURCE OUTPUT"
    exit 2
fi
zig="$(realpath "$1")"
ld="$(cd -- "$(dirname -- "$2")" && pwd)/$(basename -- "$2")"
sdk="$(realpath "$3")"
bzip="$(realpath "$4")"
out="$(realpath -m "$5")"
source="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
mkdir -p "$out"
objects="$(mktemp -d)"
trap 'rm -rf -- "$objects"' EXIT
cc=("$zig" cc -target x86_64-macos -mmacosx-version-min=26.5 -O2 -fPIC)
objc=(-idirafter "$sdk/usr/include" -F "$sdk/System/Library/Frameworks"
      -include "$source/Sources/availability-compat.h" -Wno-nullability-completeness -fblocks)
link=("$ld" -arch x86_64 -platform_version macos 26.5 26.5
      -syslibroot "$sdk" -L"$sdk/usr/lib" -F"$sdk/System/Library/Frameworks" -no_fixup_chains)
build_framework() {
    local name="$1"
    local file="$2"
    shift 2
    "${cc[@]}" "${objc[@]}" "$@" -c "$source/Sources/$file" -o "$objects/$name.o"
    "${link[@]}" -dylib -install_name "/System/Library/Frameworks/$name.framework/Versions/A/$name" \
        -compatibility_version 1 -current_version 1 "$objects/$name.o" \
        -lSystem -lobjc -lFoundation -lCoreFoundation -framework CoreGraphics -o "$out/$name"
}
build_framework EventKit EventKit.m
build_framework CoreSpotlight CoreSpotlight.m
build_framework ScriptingBridge OptionalIntegrations.m -DPD_SCRIPTING_BRIDGE
build_framework FinderSync OptionalIntegrations.m -DPD_FINDER_SYNC

bzipObjects=()
for name in blocksort huffman crctable randtable compress decompress bzlib; do
    "${cc[@]}" -D_FILE_OFFSET_BITS=64 -c "$bzip/$name.c" -o "$objects/$name.o"
    bzipObjects+=("$objects/$name.o")
done
"${link[@]}" -dylib -install_name /usr/lib/libbz2.1.0.dylib -compatibility_version 1 \
    -current_version 1.0.8 "${bzipObjects[@]}" -lSystem -o "$out/libbz2.1.0.dylib"

"${cc[@]}" "${objc[@]}" -c "$source/Sources/FoundationAdditions.m" -o "$objects/FoundationAdditions.o"
"${cc[@]}" "${objc[@]}" -c "$source/Sources/CalendarAdditions.m" -o "$objects/CalendarAdditions.o"
"${link[@]}" -dylib -install_name /usr/lib/libPDFileFoundation.dylib \
    -compatibility_version 1 -current_version 1 "$objects/FoundationAdditions.o" "$objects/CalendarAdditions.o" \
    -lSystem -lobjc -lFoundation -lCoreFoundation -o "$out/libPDFileFoundation.dylib"

if [[ -f "$source/Tests/native-fixtures.m" ]]; then
    "${cc[@]}" "${objc[@]}" -I"$source/Sources" -I"$bzip" -c \
        "$source/Tests/native-fixtures.m" -o "$objects/native-fixtures.o"
    "${link[@]}" "$objects/native-fixtures.o" "$out/EventKit" "$out/CoreSpotlight" \
        "$out/ScriptingBridge" "$out/FinderSync" "$out/libbz2.1.0.dylib" "$out/libPDFileFoundation.dylib" \
        -lFoundation -lCoreFoundation -lobjc -lSystem -o "$out/../native-fixtures"
fi
