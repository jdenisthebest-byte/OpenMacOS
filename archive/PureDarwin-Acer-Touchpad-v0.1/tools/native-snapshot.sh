#!/bin/sh
# Read-only PureDarwin diagnostics. No kext loading or sleep command.
set -u
printf '=== phase: %s ===\n' "${1:-snapshot}"
date -u; uname -a
if command -v sysctl >/dev/null 2>&1; then sysctl kern.bootargs 2>&1 || :; fi
if command -v ioreg >/dev/null 2>&1; then
  for c in PDDesignWareI2C PDI2CController PDI2CDevice PDI2CHIDDevice IOHIDEventDriver; do
    printf '\n=== %s ===\n' "$c"; ioreg -r -c "$c" -l -w 0 2>&1 || :
  done
else printf 'SKIP: ioreg not installed\n'; fi
if command -v dmesg >/dev/null 2>&1; then
  printf '\n=== relevant kernel messages ===\n'
  dmesg 2>&1 | grep -Ei 'PDACPIPlatform:.*(i2c|hid)|PDDesignWareI2C|PDI2CHID|PDTouchpad|sleep|wake|suspend|resume|panic|denied|permission' || :
fi
if command -v pmset >/dev/null 2>&1; then pmset -g log 2>&1 | tail -n 60 || :; fi
