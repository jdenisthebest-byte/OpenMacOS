#!/bin/bash
set -euo pipefail
o="$1"
upstream="$PWD/upstream/swift-collections-1.1.4/Sources"
mkdir -p "$o"
mapfile -d '' sources < <(find "$upstream"/{InternalCollectionsUtilities,OrderedCollections,RopeModule} -name '*.swift' -print0 | sort -z)
"$SWIFTC" -target x86_64-apple-macosx13.0 -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" \
    -Xcc -isystem -Xcc "$("$CLANG" -print-resource-dir)/include" -module-cache-path "$o/cache" \
    -swift-version 5 -O -whole-module-optimization -parse-as-library -module-name _FoundationCollections -package-name PureDarwinFoundation \
    -D COLLECTIONS_SINGLE_MODULE -emit-object -emit-module -emit-module-path "$o/_FoundationCollections.swiftmodule" \
    -o "$o/collections.o" "${sources[@]}"
