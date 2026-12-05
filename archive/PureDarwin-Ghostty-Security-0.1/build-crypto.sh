#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
t="$PWD/upstream/libtommath-1.3.0"
c="$PWD/upstream/libtomcrypt-1.18.2"
o="$PWD/build-darwin/crypto"
mkdir -p "$o"
export t c o CLANG PD_SDKROOT
find "$t" -maxdepth 1 -name '*.c' -print0 | xargs -0 -P 10 -I{} bash -c '
  file=$1
  if [[ ${file##*/} == bn_s_mp_rand_platform.c ]]; then
    sed "s/defined(__FreeBSD__)/defined(__FreeBSD__) || defined(__APPLE__)/" "$file" | "$CLANG" -x c -target x86_64-apple-macosx13.0 -isysroot "$PD_SDKROOT" -O2 -fvisibility=hidden -DMP_NO_DEV_URANDOM -I"$t" -c - -o "$o/${file##*/}.o"
  else
    "$CLANG" -target x86_64-apple-macosx13.0 -isysroot "$PD_SDKROOT" -O2 -fvisibility=hidden -I"$t" -c "$file" -o "$o/${file##*/}.o"
  fi
' _ '{}'
find "$c/src" -name '*.c' -print0 | xargs -0 -P 10 -I{} bash -c '
  file=$1; rel=${file#"$c/src/"}; obj=${rel//\//_}
  "$CLANG" -target x86_64-apple-macosx13.0 -isysroot "$PD_SDKROOT" -O2 -fvisibility=hidden -Wno-deprecated-declarations \
    -DLTC_SOURCE -DLTM_DESC -DLTC_DER_MAX_RECURSION=8 \
    -I"$c/src/headers" -I"$t" -c "$file" -o "$o/ltc_$obj.o"
' _ '{}'
