#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
o="$PWD/build-additive"
target=x86_64-apple-macosx13.0
mkdir -p "$o"
compile() { "$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -O2 -Wall -Wextra -Werror "$@"; }
link() { "$LD64" -arch x86_64 -platform_version macos 13.0 13.0 -no_fixup_chains -syslibroot "$PD_SDKROOT" "$@"; }
compile -c Sources/SpawnFchdir.c -o "$o/spawn.o"
compile -c Sources/VectorIO.c -o "$o/vector.o"
link -dylib -install_name /usr/lib/libPDSpawn.dylib -compatibility_version 1.0.0 -current_version 1.0.0 \
    -o "$o/libPDSpawn.dylib" "$o/spawn.o" "$o/vector.o" upstream/GuestLibSystem.B.dylib
python3 add-system-reexport.py upstream/GuestLibSystem.B.dylib "$o/libSystem.B.dylib"
compile -c Tests/SpawnFixture.c -o "$o/fixture.o"
compile -c Tests/VectorFixture.c -o "$o/vector-fixture.o"
link -o "$o/spawn-fixture" "$o/fixture.o" upstream/GuestLibSystem.B.dylib "$o/libPDSpawn.dylib"
link -o "$o/vector-fixture" "$o/vector-fixture.o" upstream/GuestLibSystem.B.dylib "$o/libPDSpawn.dylib"
