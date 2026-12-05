#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/../toolchain.env"
k="$PD_LAB/catch-up/SwiftUI"
"$CLANG" -target x86_64-apple-macos13.3 -isysroot "$PD_SDKROOT" -fno-objc-arc -Wall -Wextra -Werror -O2 -c "$k/Sources/EffectPixels.c" -o "$k/effect-pixels.o"
"$CLANG" -target x86_64-apple-macos13.3 -isysroot "$PD_SDKROOT" -fno-objc-arc -Wall -Wextra -Werror -O2 -c "$k/Tests/EffectNative.m" -o "$k/effect-native.o"
"$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" -o "$k/effect-native" "$k/effect-native.o" "$k/effect-pixels.o" -framework AppKit -framework CoreGraphics -lobjc -lSystem
