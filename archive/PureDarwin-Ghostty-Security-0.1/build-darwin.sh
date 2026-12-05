#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
: "${BASE_SECURITY:?Set BASE_SECURITY to the original PureDarwin Security Mach-O binary}"
o="$PWD/build-darwin"
tools="$(dirname "$LD64")"
target=x86_64-apple-macosx13.0
python3 relocate-base.py "$BASE_SECURITY" "$o/libSecurityBase.dylib"
"$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -O2 -Wall -Wextra -Werror \
  -Wno-deprecated-declarations -DLTM_DESC -Iupstream/libtomcrypt-1.18.2/src/headers \
  -c Sources/SecurityCompat.m -o "$o/SecurityCompat.o"
link() {
   "$LD64" -arch x86_64 -platform_version macos 13.0 13.0 -no_fixup_chains -syslibroot "$PD_SDKROOT" \
       "$PD_SDKROOT/usr/lib/libCoreFoundation.dylib" -framework Foundation -lobjc -lSystem "$@"
}
link -dylib -dead_strip -install_name /System/Library/Frameworks/Security.framework/Versions/A/Security \
  -o "$o/Security" "$o/SecurityCompat.o" "$o"/crypto/*.o -reexport_library "$o/libSecurityBase.dylib"
"$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -O2 -Wall -Wextra -Werror \
  -I Sources -c Tests/Verify.m -o "$o/probe.o"
link -L"$o" -o "$o/fixture" "$o/probe.o" "$o/Security"
