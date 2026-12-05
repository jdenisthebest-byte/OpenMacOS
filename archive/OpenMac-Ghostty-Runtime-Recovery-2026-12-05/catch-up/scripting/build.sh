#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source ../../toolchain.env
stock="$PD_SDKROOT/usr/lib/libFoundation.dylib"
clang=(-target x86_64-apple-macosx13.3 -isysroot "$PD_SDKROOT" -O2 -Wall -Wextra -Werror)
ld=(-arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT")
"$CLANG" "${clang[@]}" -c PDScripting.m -o PDScripting.o
"$LD64" "${ld[@]}" -dylib -install_name /usr/lib/libPDScripting.dylib -o libPDScripting.dylib PDScripting.o "$stock" -lobjc -lSystem
"$CLANG" "${clang[@]}" -c ScriptingFixture.m -o ScriptingFixture.o
"$LD64" "${ld[@]}" -o scripting-fixture ScriptingFixture.o libPDScripting.dylib "$stock" -lobjc -lSystem
