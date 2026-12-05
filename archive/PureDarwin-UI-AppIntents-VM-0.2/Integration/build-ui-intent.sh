#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
export PD_TARGET_CC="${PD_TARGET_CC:-$root/Integration/pd-target-cc}"
if [ ! -f AppIntents/build/libPDAppIntents.dylib ]; then
    AppIntents/build-darwin.sh
fi
out=Integration/build
mkdir -p "$out"
cp AppIntents/build/libPDAppIntents.dylib "$out/"
"$PD_TARGET_CC" -O2 -Wall -Wextra -Werror -Wno-fuse-ld-path -fblocks -fno-objc-arc \
  -ISwiftUI/src -IAppIntents/include SwiftUI/src/PDViewModel.c SwiftUI/src/PDSwiftUI.m \
  Integration/UIIntentFixture.m -L"$out" -lPDAppIntents \
  -framework AppKit -framework Foundation -lobjc -o "$out/pd-ui-intent-fixture"
