#!/bin/sh
set -eu
kit=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT HUP INT TERM
"${CXX:-c++}" -std=c++11 -Wall -Wextra -Werror -fsanitize=undefined -I "$kit/tools" "$kit/tests/gesture_test.cpp" -o "$tmp/gesture-test"
"$tmp/gesture-test"
PYTHONDONTWRITEBYTECODE=1 python3 "$kit/tests/test_detect.py"
for p in "$kit"/patches/*.patch; do git apply --numstat "$p"; done
python3 "$kit/tests/check_patch_fixture.py"
printf 'Patch syntax parsed; full checkout check is separate.\n'
