#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
D="$PWD/upstream/swift-foundation-swift-6.0.3-RELEASE/Sources/FoundationEssentials"
O="$PWD/build-darwin"
python DataPort/prepare-data.py "$D/Data" "$O/datasrc"
"$CLANG" -target x86_64-apple-macosx13.0 -isysroot "$PD_SDKROOT" -fno-objc-arc -Wall -Wextra -Werror -c DataPort/CCompat.m -o "$O/databridge.o"
"$SWIFTC" -target x86_64-apple-macosx13.0 -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" -I "$PWD/DataPort" \
-Xcc -isystem -Xcc "$("$CLANG" -print-resource-dir)/include" -module-cache-path "$O/cache-data" -DNO_FILESYSTEM \
-swift-version 6 -O -parse-as-library -whole-module-optimization -enable-library-evolution -module-name Foundation \
-emit-module -emit-module-path "$O/DataTry.swiftmodule" -emit-object -o "$O/DataTry.o" "$O/datasrc/"*.swift DataPort/PortableBridge.swift DataPort/JSONEncoder.swift
