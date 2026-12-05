#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 5 ]]; then
    echo 'Usage: bash build-providers.sh CLANG LD64 SDK AVAILABILITY_HEADER OUTPUT' >&2
    exit 2
fi

compiler=$1
linker=$2
sdk=$(realpath "$3")
availability=$(realpath "$4")
output=$(realpath -m "$5")
source_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
objects=$(mktemp -d)
trap 'rm -rf "$objects"' EXIT
mkdir -p "$output/overlay/payload" "$output/fixtures"

compile=("$compiler" -target x86_64-apple-macos26.5 -O2 -fPIC -fblocks
         -isystem "$sdk/include" -include "$availability" -D_DARWIN_C_SOURCE
         -D__DARWIN_ONLY_UNIX_CONFORMANCE=1 -Wno-nullability-completeness)
link=("$linker" -arch x86_64 -platform_version macos 26.5 26.5 -no_fixup_chains
      -syslibroot "$sdk")
foundation=("$sdk/usr/lib/libSystem.B.dylib" "$sdk/usr/lib/libobjc.A.dylib"
            "$sdk/usr/lib/libFoundation.dylib")

build_provider() {
    local framework=$1 source=$2 path="/System/Library/Frameworks/$1.framework/Versions/A/$1"
    "${compile[@]}" -c "$source_dir/providers/$source.m" -o "$objects/$source.o"
    "${link[@]}" -dylib -install_name "$path" -compatibility_version 1 -current_version 1 \
        "$objects/$source.o" "${foundation[@]}" -o "$output/overlay/payload/$framework"
}

build_provider CryptoTokenKit TokenWatcher
build_provider CallKit CallObserver
"${compile[@]}" -c "$source_dir/providers/CoreMediaIO.c" -o "$objects/CoreMediaIO.o"
"${link[@]}" -dylib -install_name /System/Library/Frameworks/CoreMediaIO.framework/Versions/A/CoreMediaIO \
    -compatibility_version 1 -current_version 1 "$objects/CoreMediaIO.o" "${foundation[0]}" \
    -o "$output/overlay/payload/CoreMediaIO"
"${compile[@]}" -c "$source_dir/fixtures/ProvidersFixture.m" -o "$objects/ProvidersFixture.o"
"${link[@]}" "$objects/ProvidersFixture.o" "${foundation[@]}" \
    "$output/overlay/payload/CryptoTokenKit" "$output/overlay/payload/CallKit" \
    "$output/overlay/payload/CoreMediaIO" -o "$output/fixtures/providers-fixture"

python3 - "$output/overlay" <<'PY'
import hashlib
import json
from pathlib import Path
import sys

overlay = Path(sys.argv[1])
files = []
for name in ("CryptoTokenKit", "CallKit", "CoreMediaIO"):
    files.append({
        "file": name,
        "target": f"/System/Library/Frameworks/{name}.framework/Versions/A/{name}",
        "sha256": hashlib.sha256((overlay / "payload" / name).read_bytes()).hexdigest(),
    })
(overlay / "manifest.json").write_text(json.dumps({"format": 1, "files": files}, indent=2) + "\n")
PY
