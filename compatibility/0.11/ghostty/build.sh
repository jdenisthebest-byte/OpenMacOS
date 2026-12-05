#!/bin/bash
set -euo pipefail
[[ $# == 5 ]] || { echo "Usage: bash build.sh CLANG LD64 SDK V09_SOURCE OUTPUT" >&2; exit 2; }
compiler=$(realpath "$1")
linker=$2
sdk=$(realpath "$3")
availability=$(realpath "$4/Sources/availability-compat.h")
output=$(realpath -m "$5")
source_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
mkdir -p "$output"
object_dir=$(mktemp -d)
trap 'rm -rf "$object_dir"' EXIT

compile=("$compiler" -target x86_64-apple-macos26.5 -O2 -fPIC -fblocks -isystem "$sdk/include"
         -F "$sdk" -include "$availability" -Wno-nullability-completeness)
link=("$linker" -arch x86_64 -platform_version macos 26.5 26.5 -no_fixup_chains -headerpad 0x100 -syslibroot "$sdk")
foundation=("$sdk/usr/lib/libSystem.B.dylib" "$sdk/usr/lib/libobjc.A.dylib"
            "$sdk/usr/lib/libFoundation.dylib" "$sdk/usr/lib/libCoreFoundation.dylib")
for name in PDGhosttyNib WindowTab PDWeakMap HomeDirectory WindowTabFixture WeakMapFixture; do
    "${compile[@]}" -c "$source_dir/$name.m" -o "$object_dir/$name.o"
done
"${link[@]}" -dylib -install_name /usr/lib/libPDGhosttyNib.dylib -compatibility_version 1 -current_version 1 \
    "$object_dir/PDGhosttyNib.o" "$object_dir/WindowTab.o" "${foundation[@]}" -o "$output/libPDGhosttyNib.dylib"
"${link[@]}" -dylib -install_name /usr/lib/libPDWeakMap.dylib -compatibility_version 1 -current_version 1 \
    "$object_dir/PDWeakMap.o" "$object_dir/HomeDirectory.o" "${foundation[@]}" -o "$output/libPDWeakMap.dylib"
"${link[@]}" "$object_dir/WindowTabFixture.o" "${foundation[@]}" \
    "$sdk/AppKit.framework/Versions/A/AppKit" "$output/libPDGhosttyNib.dylib" -o "$output/window-metadata"
"${link[@]}" "$object_dir/WeakMapFixture.o" "${foundation[@]}" "$output/libPDWeakMap.dylib" -o "$output/weak-map"
