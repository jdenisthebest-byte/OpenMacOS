#!/bin/bash
# Lab image only. It must be powered off before this tool is run.
set -euo pipefail
cd "$(dirname "$0")/../.."
build="${1:-build-attributed}"
[[ "$build" = build-attributed || "$build" = build-kvo || "$build" = build-final || "$build" = build-string || "$build" = build-objects || "$build" = build-undo || "$build" = build-archive || "$build" = build-secure || "$build" = build-combined ]]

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
    probe="$f/Tests/guest-foundation-fast.sh"
    if [[ "${PD_GHOSTTY_ONLY:-0}" == 1 ]]; then
        probe="$staged/ghostty-only.sh"
        awk '/^if \[ -x \/opt\/pd-probe\/cloudkit-compat-fixture/{skip=1}
             /^echo PD_SWIFT_APPINTENTS_VM_END/{skip=0}
             !skip' "$f/Tests/guest-foundation-fast.sh" > "$probe"
    fi
    printf "rm /opt/pd-probe/run-probe\nwrite %s /opt/pd-probe/run-probe\nset_inode_field /opt/pd-probe/run-probe mode 0100755\n" "$probe" > "$staged/probe.cmd"
    "$d" -w -f "$staged/probe.cmd" "$v"
fi
if [[ "${PD_OBSERVATION_PROBE:-0}" == 1 ]]; then
    ob=pd-observation-native/build-darwin
    for target in /usr/lib/swift/libswiftObservation.dylib /opt/pd-probe/observation-fixture; do
        if "$d" -R "stat $target" "$v" 2>&1 | grep -q 'Inode:'; then
            "$d" -w -R "rm $target" "$v"
        fi
    done
    printf 'write %s/libswiftObservation.dylib /usr/lib/swift/libswiftObservation.dylib\nwrite %s/fixture /opt/pd-probe/observation-fixture\nset_inode_field /usr/lib/swift/libswiftObservation.dylib mode 0100755\nset_inode_field /opt/pd-probe/observation-fixture mode 0100755\n' "$ob" "$ob" > "$staged/observation.cmd"
    "$d" -w -f "$staged/observation.cmd" "$v"
    "$d" -R "dump /usr/lib/swift/libswiftObservation.dylib $staged/Observation" "$v"
    "$d" -R "dump /opt/pd-probe/observation-fixture $staged/observation-fixture" "$v"
    cmp "$ob/libswiftObservation.dylib" "$staged/Observation"
    cmp "$ob/fixture" "$staged/observation-fixture"
    "$d" -R "dump /opt/pd-probe/NetNewsWire.app/Contents/MacOS/NetNewsWire $staged/NetNewsWire" "$v"
    cmp pd-candidate/NetNewsWire.app/Contents/MacOS/NetNewsWire "$staged/NetNewsWire"
    sha256sum "$staged/NetNewsWire"
fi
put_lab_file() {
    local src=$1 target=$2 dest="$staged/cmp-file"
    [[ -s "$src" ]]
    if "$d" -R "stat $target" "$v" 2>&1 | grep -q 'Inode:'; then "$d" -w -R "rm $target" "$v"; fi
    "$d" -w -R "write $src $target" "$v"
    "$d" -w -R "set_inode_field $target mode 0100755" "$v"
    rm -f "$dest"
    "$d" -R "dump $target $dest" "$v"
    cmp "$src" "$dest"
}
if [[ "${PD_SHARED_PROBES:-0}" == 1 ]]; then
    ck=pd-cloudkit-next/build-fixed
    framework=/System/Library/Frameworks/CloudKit.framework
    for dir in "$framework" "$framework/Versions" "$framework/Versions/A"; do
       if ! "$d" -R "stat $dir" "$v" 2>&1 | grep -q 'Inode:'; then "$d" -w -R "mkdir $dir" "$v"; fi
    done
    put_lab_file "$ck/CloudKit.framework/Versions/A/CloudKit" "$framework/Versions/A/CloudKit"
    put_lab_file "$ck/cloudkit-smoke" /opt/pd-probe/cloudkit-compat-fixture
    sq=pd-sqlite-native/build-darwin
    put_lab_file "$sq/libsqlite3.dylib" /usr/lib/libsqlite3.dylib
    put_lab_file "$sq/fixture" /opt/pd-probe/sqlite-dylib-fixture
fi
if [[ "${PD_SPAWN_ADDITIVE:-0}" == 1 ]]; then
    spawn=pd-libsystem-spawn/build-additive
    "$d" -R "dump /usr/lib/libSystem.B.dylib $staged/libSystem.original" "$v"
    cmp pd-libsystem-spawn/upstream/GuestLibSystem.B.dylib "$staged/libSystem.original"
    put_lab_file "$spawn/libPDSpawn.dylib" /usr/lib/libPDSpawn.dylib
    put_lab_file "$spawn/libSystem.B.dylib" /usr/lib/libSystem.B.dylib
    put_lab_file "$spawn/spawn-fixture" /opt/pd-probe/spawn-fchdir-fixture
    put_lab_file "$spawn/vector-fixture" /opt/pd-probe/vector-fixture
fi
if [[ "${PD_REFRESH_SPAWN:-0}" == 1 ]]; then
    put_lab_file pd-libsystem-spawn/build-additive/spawn-fixture /opt/pd-probe/spawn-fchdir-fixture
fi
if [[ "${PD_APPINTENTS_LOCALIZED:-0}" == 1 ]]; then
    variant="${PD_APPINTENTS_VARIANT:-localized}"
    [[ "$variant" = localized || "$variant" = property ]]
    ai="pd-appintents-$variant/build-darwin"
    put_lab_file "$ai/AppIntents" /System/Library/Frameworks/AppIntents.framework/Versions/A/AppIntents
    put_lab_file "$ai/fixture" /opt/pd-probe/appintents-localized-fixture
fi
echo '4b30ac9b049cdf9eb75b6d8c7764856c2b882de97c688dce8a1b80916b55271b  ghostty' | (cd "$staged" && sha256sum -c)
dd if="$v" of=pd-appintents-swift-vm/test.img bs=4M oflag=seek_bytes seek="$(cat pd-vm/root-offset)" conv=notrunc status=none
