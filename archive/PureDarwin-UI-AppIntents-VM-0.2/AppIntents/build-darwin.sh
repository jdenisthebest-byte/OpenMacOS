#!/bin/sh
# SPDX-License-Identifier: MIT
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
out=${PD_INTENTS_OUTPUT:-"$root/build"}
target_cc=${PD_TARGET_CC:-"$root/../Integration/pd-target-cc"}
mkdir -p "$out"
"$target_cc" -O2 -std=c11 -Wall -Wextra -Werror -Wno-error=fuse-ld-path -I"$root/include"   "$root/src/PDAppIntents.c" "$root/tests/local_intents_probe.c" -o "$out/local_intents_probe"
"$target_cc" -O2 -std=c11 -Wall -Wextra -Werror -Wno-error=fuse-ld-path -I"$root/include"   -dynamiclib "$root/src/PDAppIntents.c" -Wl,-install_name,@loader_path/libPDAppIntents.dylib   -compatibility_version 0.1 -current_version 0.1 -o "$out/libPDAppIntents.dylib"
"$target_cc" -O2 -std=c11 -Wall -Wextra -Werror -Wno-error=fuse-ld-path -I"$root/include"   "$root/tests/local_intents_probe.c" -L"$out" -lPDAppIntents -o "$out/local_intents_dynamic_probe"
