#!/bin/bash
set -euo pipefail
if [[ $# != 8 ]]; then
    echo "Usage: $0 ZIG LD64 SDK XAR_SOURCE LIBXML2_SOURCE LIBXML2_CONFIG BZIP2_SOURCE OUTPUT"
    exit 2
fi
zig="$(realpath "$1")"
ld="$(cd -- "$(dirname -- "$2")" && pwd)/$(basename -- "$2")"
sdk="$(realpath "$3")"
xar="$(realpath "$4")"
xml="$(realpath "$5")"
config="$(realpath "$6")"
bzip="$(realpath "$7")"
out="$(realpath -m "$8")"
source="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
objects="$(mktemp -d)"
trap 'rm -rf -- "$objects"' EXIT
mkdir -p "$out" "$objects/include/CommonCrypto"
cp "$source/Sources/Xar/CommonDigestSPI.h" "$objects/include/CommonCrypto/"
cp "$source/Sources/Xar/config.h" "$objects/include/"
sed 's/@XAR_VERSION@/1.8/' "$xar/include/xar.h.in" > "$objects/include/xar.h"
cc=("$zig" cc -target x86_64-macos -mmacosx-version-min=26.5 -O2 -fPIC
    -idirafter "$sdk/usr/include" -Wno-deprecated-declarations -include stdlib.h)
xmlObjects=()
for unit in buf chvalid dict encoding entities error globals hash list parser parserInternals SAX2 \
            threads tree uri valid xmlIO xmlmemory xmlstring c14n catalog debugXML HTMLparser \
            HTMLtree xmlmodule xmlsave pattern xmlreader xmlregexp relaxng xmlschemas \
            xmlschemastypes schematron xmlwriter xinclude xpath xlink xpointer; do
    "${cc[@]}" -I"$config" -I"$xml/include" -DLIBXML_STATIC -fvisibility=hidden \
        -c "$xml/$unit.c" -o "$objects/xml-$unit.o"
    xmlObjects+=("$objects/xml-$unit.o")
done
xarObjects=()
for unit in archive arcmod b64 bzxar darwinattr data ea err ext2 fbsdattr filetree hash io \
            linuxattr lzmaxar macho script signature stat subdoc util zxar; do
    "${cc[@]}" -I"$objects/include" -I"$bzip" -I"$config/include" -I"$xml/include" -I"$config" \
        -c "$xar/lib/$unit.c" -o "$objects/$unit.o"
    xarObjects+=("$objects/$unit.o")
done
echo "_xar_*" > "$objects/exports"
link=("$ld" -arch x86_64 -platform_version macos 26.5 26.5
      -syslibroot "$sdk" -L"$sdk/usr/lib" -no_fixup_chains)
"${link[@]}" -dylib -install_name /usr/lib/libxar.1.dylib -compatibility_version 1.0 \
    -current_version 1.8 -o "$out/libxar.1.dylib" -exported_symbols_list "$objects/exports" "${xarObjects[@]}" "${xmlObjects[@]}" \
    "$out/libbz2.1.0.dylib" -lSystem "$sdk/usr/lib/libz.1.dylib" "$sdk/usr/lib/libcurl.4.dylib"
