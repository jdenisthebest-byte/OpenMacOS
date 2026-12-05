#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
b=$PWD/bins
export LD_LIBRARY_PATH="$b/usr/lib/x86_64-linux-gnu"
cp "$b/usr/share/OVMF/OVMF_VARS_4M.fd" "$2-vars.fd"
exec "$b/usr/bin/qemu-system-x86_64" -L "$b/usr/share/qemu" -machine q35,accel=tcg -cpu EPYC-Rome,check=off -smp 4 -m 4096 -drive "if=pflash,format=raw,readonly=on,file=$b/usr/share/OVMF/OVMF_CODE_4M.fd" -drive "if=pflash,format=raw,file=$2-vars.fd" -drive "if=none,id=boot,format=raw,file=$1,snapshot=on" -device virtio-blk-pci,drive=boot -nic none -vga std -display none -serial "file:$2.log" -monitor stdio -no-reboot
