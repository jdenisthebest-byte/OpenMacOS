#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out="${PD_OUTPUT:-$PWD/build-darwin}"
target=x86_64-apple-macosx13.0
mkdir -p "$out/cache" "$out/SwiftSource"
for n in Observable ObservationRegistrar ObservationTracking ThreadLocal; do
    sed -E 's/SwiftStdlib (5\.9|6\.0)/macOS 13.0/g' "upstream/$n.swift" > "$out/SwiftSource/$n.swift"
done
"$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -O2 -Wall -Wextra -Werror -c Sources/POSIX.c -o "$out/posix.o"
compile() {
    "$SWIFTC" -target "$target" -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" -I "$PWD/Sources" -I "$out" \
       -Xcc -isystem -Xcc "$("$CLANG" -print-resource-dir)/include" -module-cache-path "$out/cache" -swift-version 5 -O -parse-as-library "$@"
}
link() {
    "$LD64" -arch x86_64 -platform_version macos 13.0 13.0 -no_fixup_chains -syslibroot "$PD_SDKROOT" "$PD_SWIFT_LIBDIR/libswiftCore.dylib" -lSystem "$@"
}
compile -enable-library-evolution -whole-module-optimization -module-name Observation -emit-object -emit-module \
    -emit-module-path "$out/Observation.swiftmodule" -o "$out/Observation.o" "$out/SwiftSource/"*.swift Sources/CriticalState.swift
link -dylib -install_name /usr/lib/swift/libswiftObservation.dylib -compatibility_version 1.0 -current_version 1.0 \
    -o "$out/libswiftObservation.dylib" "$out/Observation.o" "$out/posix.o"
compile -emit-object -o "$out/fixture.o" Tests/Observer.swift
link -o "$out/fixture" "$out/fixture.o" "$out/libswiftObservation.dylib"
