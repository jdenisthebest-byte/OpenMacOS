#!/bin/bash
set -euo pipefail
if [[ $# != 3 || ! -f "$1" || ! -f "$2" || ! -f "$3" ]]; then
    printf 'Usage: %s OUTPUT.img OVMF_CODE_4M.fd OVMF_VARS_4M.fd\n' "$0" >&2
    exit 2
fi
img="$(realpath "$1")"; code="$(realpath "$2")"; template="$(realpath "$3")"
for path in "$img" "$code" "$template"; do
    [[ "$path" != *,* ]] || { echo "Paths cannot contain commas." >&2; exit 2; }
done
vars="$(mktemp)"
trap 'rm -f "$vars"' EXIT
cp "$template" "$vars"
# Fresh firmware state and disposable guest writes; only the image is attached.
"${QEMU_X86_64:-qemu-system-x86_64}" \
    -machine q35,accel=tcg -cpu EPYC-Rome,check=off -smp 4 -m 4096 \
    -drive "if=pflash,format=raw,readonly=on,file=$code" \
    -drive "if=pflash,format=raw,file=$vars" \
    -drive "if=none,id=boot,format=raw,file=$img,snapshot=on" \
    -device virtio-blk-pci,drive=boot \
    -nic none -vga std -serial "file:puredarwin-boot.log" -no-reboot
