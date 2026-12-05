#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p build
${CC:-clang} -mmacosx-version-min=13.0 -O2 -fno-objc-arc -fblocks \
    -framework AppKit -framework Foundation -lobjc \
    src/PDViewModel.c src/PDSwiftUI.m src/fixture.m -o build/pd-swiftui-fixture
