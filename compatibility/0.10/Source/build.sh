#!/usr/bin/env bash
set -euo pipefail
if [[ $# != 5 ]]; then
    echo "Usage: bash build.sh CLANG LD64 EXTRACTED_SDK COMPATIBILITY_0.9_SOURCE_DIR OUTPUT" >&2
    exit 2
fi
clang=$(command -v "$1")
linker=$(command -v "$2")
sdk=$(realpath "$3")
previous=$(realpath "$4")
output=$(realpath -m "$5")
source=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
mkdir -p "$output"
objects=$(mktemp -d)
trap 'rm -rf "$objects"' EXIT

compile=("$clang" -target x86_64-apple-macos26.5 -O2 -fPIC -fblocks -Wno-nullability-completeness
         -isystem "$sdk/include" -F "$sdk" -include "$previous/Sources/availability-compat.h")
sources=(unix-select.c mach-sections.c signpost.c menu-notifications.m view-controller.m
         date-symbols.m chroma-locations.m keychain.c core-math.c run-unprivileged.c fixture.m)
for file in "${sources[@]}"; do
    "${compile[@]}" -c "$source/$file" -o "$objects/${file%.*}.o"
done

link=("$linker" -arch x86_64 -platform_version macos 26.5 26.5 -no_fixup_chains -headerpad 0x100 -syslibroot "$sdk")
system="$sdk/libSystem.B.dylib"
core="$sdk/libCoreFoundation.dylib"
objc=("$sdk/libobjc.A.dylib" "$sdk/libFoundation.dylib" "$core")
mkdir -p "$output/payload"
build_library() {
    local name=$1 object=$2
    shift 2
    "${link[@]}" -dylib -install_name "/usr/lib/$name" -compatibility_version 1 -current_version 1 \
        "$objects/$object.o" "$system" "$@" -o "$output/payload/$name"
}
build_library libOpenMacSystem.dylib unix-select "$objects/mach-sections.o" "$objects/signpost.o"
build_library libOpenMacAppKit.dylib menu-notifications "$objects/view-controller.o" "${objc[@]}" "$sdk/AppKit.framework/Versions/A/AppKit"
build_library libOpenMacFoundation.dylib date-symbols "${objc[@]}"
build_library libOpenMacCoreVideo.dylib chroma-locations "$core"
build_library libOpenMacKeychain.dylib keychain
build_library libOpenMacCoreMath.dylib core-math
"${link[@]}" "$objects/run-unprivileged.o" "$system" -o "$output/run-unprivileged"
"${link[@]}" "$objects/fixture.o" "$system" "${objc[@]}" "$sdk/AppKit-C" \
    "$output/payload/libOpenMacAppKit.dylib" "$output/payload/libOpenMacCoreVideo.dylib" \
    "$output/payload/libOpenMacSystem.dylib" "$output/payload/libOpenMacKeychain.dylib" -o "$output/runtime-fixture"
python3 "$source/assemble.py" "$sdk" "$previous/Sources/append-reexport.py" "$output"
