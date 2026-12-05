#!/bin/bash
set -euo pipefail
o="$1/cmark"
src="$PWD/upstream/cmark-0.31.1/src"
mkdir -p "$o"
printf '#define CMARK_EXPORT __attribute__((visibility("hidden")))\n#define CMARK_NO_EXPORT __attribute__((visibility("hidden")))\n' >"$o/cmark_export.h"
sed -e 's/@PROJECT_VERSION_MAJOR@/0/g' -e 's/@PROJECT_VERSION_MINOR@/31/g' -e 's/@PROJECT_VERSION_PATCH@/1/g' "$src/cmark_version.h.in" >"$o/cmark_version.h"
cp "$src/cmark.h" "$o/"
printf 'module PDCMark { header "cmark.h" export * }\n' >"$o/module.modulemap"
for f in "$src/"*.c; do
    [[ ${f##*/} == main.c ]] && continue
    "$CLANG" -target x86_64-apple-macosx13.0 -isysroot "$PD_SDKROOT" -I"$o" -O2 -c "$f" -o "$o/$(basename "${f%.c}").o"
done
