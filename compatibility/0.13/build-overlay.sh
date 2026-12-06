#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 7 ]]; then
    echo 'Usage: bash build-overlay.sh CLANG LD64 SWIFT_FRONTEND SDK SWIFT_DARWIN_RESOURCES RESOLVER_HEADERS OUTPUT' >&2
    exit 2
fi
compiler=$1
linker=$2
swift=$(realpath "$3")
sdk=$(realpath "$4")
swift_resources=$(realpath "$5")
resolver_headers=$(realpath "$6")
output=$(realpath -m "$7")
version_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo=$(realpath "$version_dir/../..")
sources="$version_dir/providers"
objects=$(mktemp -d)
trap 'rm -rf "$objects"' EXIT
payload="$output/overlay/payload"
targets="$objects/targets.tsv"
mkdir -p "$payload" "$output/fixtures" "$output/modules"

frameworks="$sdk/System/Library/Frameworks"
availability="$repo/compatibility/0.9/Source/Sources/availability-compat.h"
compile=("$compiler" -target x86_64-apple-macos26.5 -O2 -fPIC -fblocks
         -isystem "$sdk/usr/include" -F "$frameworks" -include "$availability"
         -D_DARWIN_C_SOURCE -D__DARWIN_ONLY_UNIX_CONFORMANCE=1
         -Wno-nullability-completeness -Wno-literal-range)
link=("$linker" -arch x86_64 -platform_version macos 26.5 26.5 -no_fixup_chains -syslibroot "$sdk")
system="$sdk/usr/lib/libSystem.B.dylib"
core_foundation="$sdk/usr/lib/libCoreFoundation.dylib"
foundation=("$system" "$sdk/usr/lib/libobjc.A.dylib" "$sdk/usr/lib/libFoundation.dylib")
graphics=("$core_foundation" "$frameworks/CoreGraphics.framework/Versions/A/CoreGraphics"
          "$frameworks/CoreText.framework/Versions/A/CoreText")
appkit="$frameworks/AppKit.framework/Versions/A/AppKit"
security="$frameworks/Security.framework/Versions/A/Security"
swift_core="$sdk/usr/lib/swift/libswiftCore.dylib"

install_id() {
    printf '/System/Library/Frameworks/%s.framework/Versions/A/%s' "$1" "$1"
}
link_provider() {
    local name=$1 install_name=$2
    shift 2
    "${link[@]}" -dylib -install_name "$install_name" -compatibility_version 1 -current_version 1 \
        "$@" -o "$payload/$name"
    printf '%s\t%s\n' "$name" "$install_name" >> "$targets"
}
framework() {
    local name=$1 source=$2
    shift 2
    "${compile[@]}" -c "$sources/$source" -o "$objects/$name.o"
    link_provider "$name" "$(install_id "$name")" "$objects/$name.o" "$@"
}

for framework_name in CoreBluetooth CoreML CoreWLAN Photos Speech; do
    framework "$framework_name" "$framework_name.m" "${foundation[@]}"
done
framework MediaAccessibility MediaAccessibility.c "$system" "${graphics[@]}"
framework SecurityInterface SecurityInterface.m "${foundation[@]}" "$appkit" "$security" "$core_foundation"
framework LocalAuthenticationEmbeddedUI LocalAuthenticationEmbeddedUI.m "${foundation[@]}" "$appkit"
"${compile[@]}" -c "$sources/PowerTelemetry.c" -o "$objects/PowerTelemetry.o"
for name in libpmenergy.dylib libpmsample.dylib; do
    link_provider "$name" "/usr/lib/$name" "$objects/PowerTelemetry.o" "$system"
done

picker="$sources/PhotoPicker"
"${compile[@]}" -c "$picker/PhotoPicker.m" -o "$objects/PhotoPicker.o"
"$swift" -emit-object -emit-module-path "$output/modules/PhotosUI.swiftmodule" \
    -target x86_64-apple-macos26.5 -sdk "$sdk" -resource-dir "$swift_resources" \
    -module-cache-path "$objects/clang-cache" -I "$picker" -Xcc -I -Xcc "$sdk/usr/include" \
    -Xcc -isystem -Xcc "$("$compiler" -print-resource-dir)/include" \
    -enable-library-evolution -module-name PhotosUI -parse-as-library \
    "$picker/PhotosUI.swift" -o "$objects/PhotosUI.o"
link_provider PhotosUI "$(install_id PhotosUI)" "$objects/PhotosUI.o" "$objects/PhotoPicker.o" \
    "$swift_core" "${foundation[@]}" "$appkit"
install -m 0755 "$swift_resources/macosx/libswiftRegexBuilder.dylib" "$payload/libswiftRegexBuilder.dylib"
printf '%s\t%s\n' libswiftRegexBuilder.dylib /usr/lib/swift/libswiftRegexBuilder.dylib >> "$targets"
# PureDarwin already includes the Swift parser in its StringProcessing library.
link_provider libswift_RegexParser.dylib /usr/lib/swift/libswift_RegexParser.dylib \
    -reexport_library "$sdk/usr/lib/swift/libswift_StringProcessing.dylib" "$system"

resolver_compile=("${compile[@]}" -I "$resolver_headers" -DTARGET_OS_BRIDGE=0)
"${resolver_compile[@]}" -c "$sources/Resolver.c" -o "$objects/Resolver.o"
link_provider libOpenMacResolver.dylib /usr/lib/libOpenMacResolver.dylib "$objects/Resolver.o" "$system"
libsystem_sha=$(python3 - "$repo" <<'PY'
import json
from pathlib import Path
import sys
import zipfile

repo = Path(sys.argv[1])
with zipfile.ZipFile(repo / 'builds/OpenMac-0.10-Compatibility-Kit.zip') as kit:
    item = next(n for n in kit.namelist() if n.endswith('/overlay/manifest.json'))
    data = json.loads(kit.read(item))
print(next(f['sha256'] for f in data['files'] if f['target'] == '/usr/lib/libSystem.B.dylib'))
PY
)
python3 "$repo/compatibility/0.9/Source/Sources/append-reexport.py" "$system" "$payload/libSystem.B.dylib" \
    "$libsystem_sha" /usr/lib/libSystem.B.dylib /usr/lib/libOpenMacResolver.dylib
printf '%s\t%s\t%s\n' libSystem.B.dylib /usr/lib/libSystem.B.dylib "$libsystem_sha" >> "$targets"

"${compile[@]}" -c "$version_dir/fixtures/DesktopFixture.m" -o "$objects/DesktopFixture.o"
"${link[@]}" "$objects/DesktopFixture.o" "${foundation[@]}" "${graphics[@]}" \
    "$payload/CoreBluetooth" "$payload/CoreML" "$payload/Photos" "$payload/Speech" \
    "$payload/MediaAccessibility" -o "$output/fixtures/desktop-providers-fixture"
"${resolver_compile[@]}" -c "$version_dir/fixtures/ResolverFixture.c" -o "$objects/ResolverFixture.o"
"${link[@]}" "$objects/ResolverFixture.o" "$payload/libOpenMacResolver.dylib" "$system" \
    -o "$output/fixtures/resolver-fixture"

python3 - "$payload" "$targets" <<'PY'
import hashlib
import json
from pathlib import Path
import sys

payload = Path(sys.argv[1])
entries = []
for line in Path(sys.argv[2]).read_text().splitlines():
    name, install_name, *previous = line.split('\t')
    entry = {
        'file': name, 'target': install_name,
        'sha256': hashlib.sha256((payload / name).read_bytes()).hexdigest(),
    }
    if previous:
        entry['previous'] = previous[0]
    entries.append(entry)
(payload.parent / 'manifest.json').write_text(json.dumps({'format': 1, 'files': entries}, indent=2) + '\n')
PY
