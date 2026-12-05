#!/usr/bin/env bash
set -euo pipefail
[[ $# == 6 ]] || { echo "Usage: bash build-additions.sh CLANG LD64 SDK V09_SOURCE PUREDARWIN OUTPUT" >&2; exit 2; }
compiler=$(realpath "$1")
linker=$2
sdk=$(realpath "$3")
availability=$(realpath "$4/Sources/availability-compat.h")
upstream=$(realpath "$5")
output=$(realpath -m "$6")
source_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
mkdir -p "$output"
objects=$(mktemp -d)
trap 'rm -rf "$objects"' EXIT

compile=("$compiler" -target x86_64-apple-macos26.5 -O2 -fPIC -fblocks -isystem "$sdk/include"
         -F "$sdk" -include "$availability" -Wno-nullability-completeness
         -D__DARWIN_ONLY_UNIX_CONFORMANCE=1 -D_DARWIN_C_SOURCE)
link=("$linker" -arch x86_64 -platform_version macos 26.5 26.5 -no_fixup_chains -headerpad 0x100 -syslibroot "$sdk")
system="$sdk/usr/lib/libSystem.B.dylib"
foundation=("$system" "$sdk/usr/lib/libobjc.A.dylib" "$sdk/usr/lib/libFoundation.dylib")
graphics=("${foundation[@]}" "$sdk/usr/lib/libCoreFoundation.dylib" "$sdk/CoreGraphics.framework/Versions/A/CoreGraphics")

build_object() {
    local source=$source_dir/$1
    shift
    "${compile[@]}" "$@" -c "$source" -o "$objects/$(basename "${source%.*}").o"
}

make_library() {
    local destination=$1
    shift
    "${link[@]}" -dylib -install_name "$destination" -compatibility_version 1 -current_version 1 \
        "$@" -o "$output/${destination##*/}"
}

for source in PDFKitCompatibility PDFKitFixture AVFAudioCompatibility AVFAudioFixture; do
    build_object "word/$source.m" -Wno-literal-range
done
make_library /System/Library/Frameworks/PDFKit.framework/Versions/A/PDFKit \
    "$objects/PDFKitCompatibility.o" "${graphics[@]}"
make_library /System/Library/Frameworks/Quartz.framework/Versions/A/Quartz \
    -reexport_library "$output/PDFKit" "$system"
"${link[@]}" "$objects/PDFKitFixture.o" "${graphics[@]}" "$output/PDFKit" -o "$output/quartz-fixture"
make_library /System/Library/Frameworks/AVFAudio.framework/Versions/A/AVFAudio \
    "$objects/AVFAudioCompatibility.o" "$sdk/usr/lib/libCoreFoundation.dylib" "${foundation[@]}" \
    -reexport_library "$sdk/AVFoundation.framework/Versions/A/AVFoundation"
"${link[@]}" "$objects/AVFAudioFixture.o" "${foundation[@]}" "$output/AVFAudio" -o "$output/avfaudio-fixture"

build_object chromium/SandboxCompat.c -I "$upstream/src/Libraries/libsandbox"
build_object chromium/SandboxFixture.c
printf '%s\n' _sandbox_compile_string _sandbox_create_params _sandbox_set_param _sandbox_free_params \
    _sandbox_free_profile _sandbox_apply >"$objects/sandbox-exports"
make_library /usr/lib/libsandbox.1.dylib -exported_symbols_list "$objects/sandbox-exports" \
    "$objects/SandboxCompat.o" "$system"
"${link[@]}" "$objects/SandboxFixture.o" "$output/libsandbox.1.dylib" "$system" -o "$output/sandbox-fixture"
build_object chromium/LocalOpenDirectory.m
build_object chromium/DirectoryFixture.m
make_library /System/Library/Frameworks/OpenDirectory.framework/Versions/A/OpenDirectory \
    "$objects/LocalOpenDirectory.o" "${foundation[@]}"
"${link[@]}" "$objects/DirectoryFixture.o" "${foundation[@]}" "$output/OpenDirectory" -o "$output/directory-fixture"

build_object firefox/MenuAndText.m
make_library /usr/lib/libPDFirefoxAppKit.dylib "$objects/MenuAndText.o" "${foundation[@]}"
build_object firefox/MenuFixture.m
"${link[@]}" "$objects/MenuFixture.o" "$output/libPDFirefoxAppKit.dylib" "${foundation[@]}" \
    "$sdk/AppKit.framework/Versions/A/AppKit" -o "$output/menu-fixture"
build_object ghostty/SessionLogin.c
"${link[@]}" "$objects/SessionLogin.o" "$system" -o "$output/login"
build_object ghostty/ExitTrace.c -idirafter "$upstream/src/Libraries/libSystem/libsystem_kernel/include"
make_library /opt/openmac-compat/diagnostics/ghostty-exit-trace.dylib "$objects/ExitTrace.o" "$system"
