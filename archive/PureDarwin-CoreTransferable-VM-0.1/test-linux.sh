#!/bin/sh
# SPDX-License-Identifier: MIT
set -eu
cd "$(dirname "$0")"
cc="${SWIFTC:-swiftc}"
out="${PD_OUTPUT:-$PWD/build-linux}"
mkdir -p "$out/cache"
"$cc" -module-cache-path "$out/cache" -swift-version 6 -enable-library-evolution -emit-library \
    -emit-module -module-name CoreTransferable -emit-module-path "$out/CoreTransferable.swiftmodule" \
    -o "$out/libCoreTransferable.so" Sources/CoreTransferable.swift
"$cc" -module-cache-path "$out/cache" -swift-version 6 -parse-as-library -I"$out" -L"$out" -lCoreTransferable \
    Tests/LocalTransfer.swift -o "$out/fixture"
LD_LIBRARY_PATH="$out${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" "$out/fixture"
