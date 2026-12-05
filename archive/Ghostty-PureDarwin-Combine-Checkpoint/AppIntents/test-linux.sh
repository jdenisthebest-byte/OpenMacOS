#!/bin/sh
# SPDX-License-Identifier: MIT
set -eu
cd "$(dirname "$0")"
cc="${SWIFTC:-swiftc}"
out="${PD_OUTPUT:-$PWD/build-linux}"
mkdir -p "$out/cache"
"$cc" -module-cache-path "$out/cache" -swift-version 6 -enable-library-evolution -emit-library \
    -emit-module -module-name AppIntents -emit-module-path "$out/AppIntents.swiftmodule" \
    -o "$out/libAppIntents.so" Sources/AppIntents.swift
"$cc" -module-cache-path "$out/cache" -swift-version 6 -I"$out" -L"$out" -lAppIntents \
    Tests/TypedResult.swift -o "$out/probe"
LD_LIBRARY_PATH="$out${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" "$out/probe"
"$cc" -module-cache-path "$out/cache" -swift-version 6 -parse-as-library -I"$out" -L"$out" -lAppIntents \
    Tests/Expanded.swift -o "$out/expanded"
LD_LIBRARY_PATH="$out${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" "$out/expanded"
