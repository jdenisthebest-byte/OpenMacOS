#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
src="${SWIFT_SYSTEM_SOURCE:-$PWD/swift-system-1.6.4}/Sources/System"
out="${PD_OUTPUT:-$PWD/build-darwin}"
mkdir -p "$out/cache"
target=x86_64-apple-macosx13.0
args=(-target "$target" -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" -I "$PWD/Sources"
      -Xcc -isystem -Xcc "$("$CLANG" -print-resource-dir)/include" -module-cache-path "$out/cache"
      -swift-version 6 -O -parse-as-library)
for v in 0.0.1 0.0.2 0.0.3 1.1.0 1.1.1 1.2.0 1.2.1 1.3.0 1.3.1 1.3.2 1.4.0 1.4.1 1.4.2 1.5.0 1.6.0 1.6.1; do
    args+=(-enable-experimental-feature "AvailabilityMacro=System $v:macOS 13.0")
done
files=("$src"/FilePath/{FilePath,FilePathComponentView,FilePathComponents,FilePathParsing,FilePathString,FilePathSyntax,FilePathWindows}.swift
       "$src"/{SystemString,PlatformString,UtilConsumers}.swift "$src"/Internals/Backcompat.swift Sources/PureDarwinPOSIX.swift)
"$SWIFTC" "${args[@]}" -whole-module-optimization -enable-library-evolution -module-name System -emit-object \
   -emit-module -emit-module-path "$out/System.swiftmodule" -o "$out/System.o" "${files[@]}"
link() {
    "$LD64" -arch x86_64 -platform_version macos 13.0 13.0 -no_fixup_chains -syslibroot "$PD_SDKROOT" "$@" \
        "$PD_SWIFT_LIBDIR/libswiftCore.dylib" -lSystem
}
link -dylib -install_name /usr/lib/swift/libswiftSystem.dylib -compatibility_version 1.0 -current_version 1.0 \
    -o "$out/libswiftSystem.dylib" "$out/System.o"
"$SWIFTC" "${args[@]}" -I "$out" -emit-object -o "$out/fixture.o" Tests/FilePath.swift
link -o "$out/fixture" "$out/fixture.o" "$out/libswiftSystem.dylib"
