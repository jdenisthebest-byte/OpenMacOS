#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
o="$PWD/build-darwin"
target=x86_64-apple-macosx13.0
mkdir -p "$o"
link() { "$LD64" -arch x86_64 -platform_version macos 13.0 13.0 -no_fixup_chains -syslibroot "$PD_SDKROOT" -lSystem "$@"; }
link -dylib -install_name /usr/lib/libsqlite3.dylib -compatibility_version 9.0 -current_version 9.0 \
    -force_load "$PWD/upstream/libsqlite3.a" -o "$o/libsqlite3.dylib"
"$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -O2 -I upstream -Wall -Wextra -Werror \
    -c Tests/SQLiteFixture.c -o "$o/fixture.o"
link -o "$o/fixture" "$o/fixture.o" "$o/libsqlite3.dylib"
