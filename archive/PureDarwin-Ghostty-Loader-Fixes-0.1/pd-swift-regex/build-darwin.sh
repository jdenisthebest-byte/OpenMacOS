#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
src="${SWIFT_REGEX_SOURCE:-$PWD/swift-experimental-string-processing-swift-6.0.3-RELEASE}/Sources"
out="${PD_OUTPUT:-$PWD/build-darwin}"
mkdir -p "$out/cache" "$out/CUnicode"
printf 'module _CUnicode { header "%s" export * }\n' "$src/_CUnicode/include/UnicodeData.h" > "$out/CUnicode/module.modulemap"
target=x86_64-apple-macosx14.0
for n in UnicodeData UnicodeScalarProps; do
  "$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -O2 -c "$src/_CUnicode/$n.c" -o "$out/$n.o"
done
args=(-target "$target" -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" -I "$out" -I "$out/CUnicode"
      -Xcc -isystem -Xcc "$("$CLANG" -print-resource-dir)/include" -module-cache-path "$out/cache"
      -Xfrontend -disable-implicit-concurrency-module-import -Xfrontend -disable-implicit-string-processing-module-import
      -swift-version 5 -O -parse-as-library -whole-module-optimization)
for v in 5.7:13.0 5.8:13.3 5.9:14.0 5.10:9999 6.0:9999; do
    args+=(-Xfrontend -define-availability -Xfrontend "SwiftStdlib ${v%:*}:macOS ${v#*:}")
done
compile() {
    local module=$1; shift
    local sources=()
    mapfile -t sources < <(find "$src/$module" -name '*.swift' | sort)
    "$SWIFTC" "${args[@]}" "$@" -module-name "$module" -emit-module -emit-module-path "$out/$module.swiftmodule" \
       -emit-object -o "$out/$module.o" "${sources[@]}"
}
compile _RegexParser
compile _StringProcessing -enable-library-evolution
link() {
    "$LD64" -arch x86_64 -platform_version macos 14.0 14.0 -no_fixup_chains -syslibroot "$PD_SDKROOT" "$@" \
       "$PD_SWIFT_LIBDIR/libswiftCore.dylib" -lSystem
}
link -dylib -install_name /usr/lib/swift/libswift_StringProcessing.dylib -compatibility_version 1.0 -current_version 1.0 \
    -o "$out/libswift_StringProcessing.dylib" "$out/_RegexParser.o" "$out/_StringProcessing.o" "$out/UnicodeData.o" "$out/UnicodeScalarProps.o"
"$SWIFTC" "${args[@]}" -enable-bare-slash-regex -emit-object -o "$out/fixture.o" Tests/Regex.swift
link -o "$out/fixture" "$out/fixture.o" "$out/libswift_StringProcessing.dylib"
