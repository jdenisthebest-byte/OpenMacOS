#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p build
: "${PD_TARGET_CC:?set PD_TARGET_CC to the provided Integration/pd-target-cc script}"
"$PD_TARGET_CC" -O2 -Wall -Wextra -Werror -Wno-fuse-ld-path -fblocks -fno-objc-arc \
    src/PDViewModel.c src/PDSwiftUI.m src/fixture.m -framework AppKit -framework Foundation -lobjc -o build/pd-swiftui-fixture
