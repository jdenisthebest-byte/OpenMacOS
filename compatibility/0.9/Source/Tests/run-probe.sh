#!/bin/bash
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
export HOME=/var/root XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0
for ((i=0; i<110; i++)); do
    [[ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]] && break
    sleep 1
done
printf '\nPD_APP_PROBE_BEGIN\n'
run() {
    local label="$1"
    shift
    [[ -x "$1" ]] || return 0
    printf '\nPD_TEST %s\n' "$label"
    "$@" &
    local pid=$!
    for ((i=0; i<15; i++)); do
        kill -0 "$pid" 2>/dev/null || break
        sleep 1
    done
    if kill -0 "$pid" 2>/dev/null; then
        echo "PD_STILL_RUNNING $label"
        kill -TERM "$pid" 2>/dev/null
    fi
    wait "$pid"
    echo "PD_EXIT $label $?"
}
cd /opt/pd-probe || exit 1
run NativeFixtures ./native-fixtures
run XarFixture ./xar-fixture
run CryptoFixture ./crypto-fixture
run TrustFixture ./trust-fixture
run AccelerateFixture ./accelerate-fixture
run CoreImageFixture ./core-image-fixture
run NamedColorFixture ./named-color-fixture
run ExpatFixture ./expat-fixture
printf 'PureDarwin Keka archive canary\n' >/tmp/pd-keka-input.txt
helper=/opt/pd-probe/Keka.app/Contents/MacOS/keka7zz
if "$helper" a -tzip /tmp/pd-keka.zip /tmp/pd-keka-input.txt >/tmp/pd-keka-archive.log 2>&1 &&
   "$helper" x /tmp/pd-keka.zip -o/tmp/pd-keka-extracted >>/tmp/pd-keka-archive.log 2>&1 &&
   cmp /tmp/pd-keka-input.txt /tmp/pd-keka-extracted/pd-keka-input.txt; then
    echo PD_KEKA_ZIP_ROUNDTRIP_PASS
else
    cat /tmp/pd-keka-archive.log
    echo PD_KEKA_ZIP_ROUNDTRIP_FAIL
fi
run_gui() {
    if [[ ! -x "$3" ]]; then
        printf 'PD_MISSING_BUNDLE %s %s\n' "$1" "$3"
        return
    fi
    PD_OPEN_STATUS_ITEM="$2" DYLD_INSERT_LIBRARIES=/opt/pd-probe/window-trace.dylib run "$1" "$3"
}
run_gui CotEditor 0 ./CotEditor.app/Contents/MacOS/CotEditor
run_gui NetNewsWire 0 ./NetNewsWire.app/Contents/MacOS/NetNewsWire
run_gui Speedtest 0 /Applications/Speedtest.app/Contents/MacOS/Speedtest
run_gui MyGoMusic 0 "/Applications/MyGo Music.app/Contents/MacOS/MyGo Music"
run_gui Ghostty 0 ./Ghostty.app/Contents/MacOS/ghostty
gui_input=/tmp/pd-keka-gui-input.txt
printf 'PureDarwin Keka graphical application canary\n' >"$gui_input"
PD_OPEN_DOCUMENT="$gui_input" run_gui Keka 0 /opt/pd-probe/Keka.app/Contents/MacOS/Keka
for archive in /tmp/pd-keka-gui-input.zip /tmp/pd-keka-gui-input.7z; do
    if [[ -f "$archive" ]] && "$helper" x "$archive" -o/tmp/pd-keka-gui-extracted >/dev/null 2>&1 &&
       cmp "$gui_input" /tmp/pd-keka-gui-extracted/pd-keka-gui-input.txt; then
        echo PD_KEKA_APP_ARCHIVE_PASS
        break
    fi
done
run_gui IINA 0 ./IINA.app/Contents/MacOS/IINA
run_gui Itsycal 1 /Applications/Itsycal.app/Contents/MacOS/Itsycal
run_gui Sloth 0 /Applications/Sloth.app/Contents/MacOS/Sloth
run_gui Telegram 0 /Applications/Telegram.app/Contents/MacOS/Telegram
run_gui OmniFocus 0 /Applications/OmniFocus.app/Contents/MacOS/OmniFocus
word_dir=/Volumes/PDWord
for directory in /Volumes/*; do
    if [[ -x "$directory/Microsoft Word.app/Contents/MacOS/Microsoft Word" ]]; then
        word_dir="$directory"
        echo PD_WORD_BUNDLE_MOUNTED
        break
    fi
done
mount | grep 'PDWord\|/Volumes/' || true
run_gui Word 0 "$word_dir/Microsoft Word.app/Contents/MacOS/Microsoft Word"
echo PD_APP_PROBE_COMPLETE
