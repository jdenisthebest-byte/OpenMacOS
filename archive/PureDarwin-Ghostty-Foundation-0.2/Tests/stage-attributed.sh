#!/bin/bash
# Lab image only. It must be powered off before this tool is run.
set -euo pipefail
cd "$(dirname "$0")/../.."
build="${1:-build-attributed}"
[[ "$build" = build-attributed || "$build" = build-kvo || "$build" = build-final || "$build" = build-string || "$build" = build-objects || "$build" = build-undo || "$build" = build-archive ]]

v=pd-appintents-swift-vm/root.ext4
f=pd-foundation-native
d="$PWD/pd-tools/apt/local/usr/sbin/debugfs"
staged="$(mktemp -d)"
trap 'rm -rf "$staged"' EXIT
sed "s/build-attributed/$build/g" "$f/Tests/stage-attributed.cmd" > "$staged/stage.cmd"
"$d" -w -f "$staged/stage.cmd" "$v"
"$d" -R "dump /System/Library/Frameworks/Foundation.framework/Versions/C/Foundation $staged/Foundation" "$v"
"$d" -R "dump /opt/pd-probe/foundation-format-fixture $staged/fixture" "$v"
"$d" -R "dump /opt/pd-probe/Ghostty.app/Contents/MacOS/ghostty $staged/ghostty" "$v"
cmp "$f/$build/Foundation" "$staged/Foundation"
cmp "$f/$build/fixture" "$staged/fixture"
if [[ "${PD_FAST_PROBE:-0}" == 1 ]]; then
    printf "rm /opt/pd-probe/run-probe\nwrite %s /opt/pd-probe/run-probe\nset_inode_field /opt/pd-probe/run-probe mode 0100755\n" "$f/Tests/guest-foundation-fast.sh" > "$staged/probe.cmd"
    "$d" -w -f "$staged/probe.cmd" "$v"
fi
echo '4b30ac9b049cdf9eb75b6d8c7764856c2b882de97c688dce8a1b80916b55271b  ghostty' | (cd "$staged" && sha256sum -c)
dd if="$v" of=pd-appintents-swift-vm/test.img bs=4M oflag=seek_bytes seek="$(cat pd-vm/root-offset)" conv=notrunc status=none
