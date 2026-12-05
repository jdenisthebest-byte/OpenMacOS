#!/usr/bin/env bash
set -euo pipefail
[[ $# == 2 ]] || { echo 'Usage: bash run-vm.sh EXTRACTED_QEMU_ROOT STAGED_DIRECTORY' >&2; exit 2; }
tools=$(realpath "$1")
stage=$(realpath "$2")
[[ "$stage$tools" != *,* ]] || { echo 'Image paths cannot contain commas.' >&2; exit 2; }
export LD_LIBRARY_PATH="$tools/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
vars=$(mktemp "$stage/vars.XXXXXX.fd")
cp "$tools/usr/share/OVMF/OVMF_VARS_4M.fd" "$vars"
pid=
trap 'if [[ -n "$pid" ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; fi; rm -f "$vars"' EXIT
monitor=()
if [[ -n "${OPENMAC_QMP_PIPE:-}" ]]; then monitor=(-qmp "pipe:$OPENMAC_QMP_PIPE"); fi
display_device=(-vga std)
if [[ -f "$tools/usr/share/seabios/vgabios-stdvga.bin" ]]; then
    display_device=(-vga none -device "VGA,romfile=$tools/usr/share/seabios/vgabios-stdvga.bin")
fi
"$tools/usr/bin/qemu-system-x86_64" -L "$tools/usr/share/qemu" -machine q35,accel=tcg \
    -cpu EPYC-Rome,check=off -smp 4 -m 4096 \
    -drive "if=pflash,format=raw,readonly=on,file=$tools/usr/share/OVMF/OVMF_CODE_4M.fd" \
    -drive "if=pflash,format=raw,file=$vars" \
    -drive "if=none,id=boot,format=raw,file=$stage/boot.img,snapshot=on" -device virtio-blk-pci,drive=boot \
    -drive "if=none,id=fixtures,format=raw,file=$stage/fixtures.ext4,readonly=on" -device virtio-blk-pci,drive=fixtures \
    "${monitor[@]}" -nic none "${display_device[@]}" -display none -serial "file:$stage/serial.log" -no-reboot &
pid=$!
for ((second=0; second<600; second++)); do
    if grep -q '^OPENMAC_PROBE_COMPLETE' "$stage/serial.log" 2>/dev/null; then
        tr -d '\r' < "$stage/serial.log" |
            grep -aE '^OPENMAC_(SYSTEM|TEST|RESULT|WORKFLOW|VOLUME|ABSENT|PROVIDER_TEST|PROBE_)'
        exit 0
    fi
    kill -0 "$pid" || { tail -40 "$stage/serial.log"; exit 1; }
    sleep 1
done
tail -40 "$stage/serial.log"
exit 1
