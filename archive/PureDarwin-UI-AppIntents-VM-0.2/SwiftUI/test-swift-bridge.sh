#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p build
${CC:-cc} -std=c11 -Wall -Wextra -Werror -c tests/swift-bridge.c -o build/swift-bridge.o
${SWIFTC:-swiftc} -warnings-as-errors -module-cache-path build/module-cache -I src swift/PDSwiftUI.swift tests/main.swift build/swift-bridge.o -o build/test-swift-bridge
build/test-swift-bridge
