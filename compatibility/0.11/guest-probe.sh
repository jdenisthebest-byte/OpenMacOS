#!/bin/bash
export PATH=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
export LC_ALL=C XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0
volume=/Volumes/OpenMacLab
work=$(mktemp -d /tmp/openmac-apps.XXXXXX) || exit 1
firefoxServer=
trap 'if [[ -n "$firefoxServer" ]]; then kill "$firefoxServer" 2>/dev/null; wait "$firefoxServer" 2>/dev/null; fi; rm -rf -- "$work"' EXIT
chmod 0755 "$work"
for ((i=0; i<90; i++)); do
    [[ -r "$volume/browser-proof.html" ]] && break
    sleep 1
done
printf '\nOPENMAC_PROBE_START\nOPENMAC_SYSTEM %s\n' "$(uname -smr)"
if [[ ! -r "$volume/browser-proof.html" ]]; then
    printf 'OPENMAC_ABSENT fixtures-volume\nOPENMAC_PROBE_COMPLETE\n'
    exit 1
fi

run_case() {
    local target=$1 operation=$2 limit=$3 child elapsed status=0 ghosttyTTY= firefoxProof=
    shift 3
    printf '\nOPENMAC_TEST %s %s\n' "$target" "$operation"
    "$@" >"$work/result" 2>&1 &
    child=$!
    printf 'OPENMAC_PID %s %s %d\n' "$target" "$operation" "$child"
    for ((elapsed=0; elapsed<limit; elapsed++)); do
        kill -0 "$child" 2>/dev/null || break
        if [[ "$target" == ghostty && "$operation" == terminal* && -z "$ghosttyTTY" &&
              -s "$work/ghostty-tty" ]]; then
            ghosttyTTY=$(cat "$work/ghostty-tty")
            printf '\nOPENMAC_WORKFLOW ghostty shell-attached %s %s\n' "$ghosttyTTY" "$operation"
        fi
        if [[ "$target" == firefox ]]; then
            if [[ -z "$firefoxProof" && -s "$work/firefox-proof-$operation" ]]; then
                firefoxProof=$(cat "$work/firefox-proof-$operation")
                printf '\nOPENMAC_WORKFLOW firefox %s local-dom-and-javascript %s\n' "$operation" "$firefoxProof"
            fi
            if [[ "$operation" == window && "$elapsed" == 80 && -x "$volume/startup-sample" ]]; then
                "$volume/startup-sample" "$child"
            fi
        fi
        if [[ "$target" == ghostty && "$operation" == terminal-hidden-titlebar && "$elapsed" == 35 &&
              -x "$volume/startup-sample" ]]; then
            "$volume/startup-sample" "$child"
        fi
        sleep 1
    done
    if kill -0 "$child" 2>/dev/null; then
        kill -TERM "$child" 2>/dev/null
        sleep 1
        kill -KILL "$child" 2>/dev/null
        wait "$child" 2>/dev/null
        status=124
    else
        wait "$child" || status=$?
    fi
    cat "$work/result"
    printf '\nOPENMAC_RESULT %s %s %d\n' "$target" "$operation" "$status"
    return "$status"
}

for fixture in providers-fixture window-metadata weak-map sandbox-fixture avfaudio-fixture directory-fixture menu-fixture edge-insets-fixture; do
    if [[ -x "$volume/$fixture" ]]; then
        run_case "$fixture" behavior 20 "$volume/$fixture"
    fi
done
if [[ -x "$volume/quartz-fixture" ]]; then
    run_case quartz-fixture behavior 20 "$volume/quartz-fixture" "$volume/word-proof.pdf"
fi

ghostty="$volume/apps/ghostty/Ghostty.app"
if [[ -x "$ghostty/Contents/MacOS/ghostty" ]]; then
    if [[ ! -e "/Applications/Ghostty.app" ]] && cp -pPR "$ghostty" /Applications/; then
        for ((i=0; i<35; i++)); do
            [[ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]] && break
            sleep 1
        done
        if [[ -x "$volume/ghostty-shell-proof" ]]; then
            diagnostics=()
            if [[ -r "$volume/ghostty-exit-trace.dylib" ]]; then
                diagnostics=(env DYLD_INSERT_LIBRARIES="$volume/ghostty-exit-trace.dylib")
            fi
            GHOSTTY_LOG=stderr GHOSTTY_MAC_LAUNCH_SOURCE=cli OPENMAC_GHOSTTY_PROOF="$work/ghostty-tty" \
                run_case ghostty terminal 55 "${diagnostics[@]}" /Applications/Ghostty.app/Contents/MacOS/ghostty \
                --shell-integration=none -e "$volume/ghostty-shell-proof"
            status=$?
            if [[ "$status" != 0 && "$status" != 124 ]]; then
                rm -f "$work/ghostty-tty"
                GHOSTTY_LOG=stderr GHOSTTY_MAC_LAUNCH_SOURCE=cli OPENMAC_GHOSTTY_PROOF="$work/ghostty-tty" \
                    run_case ghostty terminal-hidden-titlebar 80 "${diagnostics[@]}" /Applications/Ghostty.app/Contents/MacOS/ghostty \
                    --macos-titlebar-style=hidden --window-decoration=none --shell-integration=none \
                    -e "$volume/ghostty-shell-proof"
            fi
        else
            GHOSTTY_LOG=stderr GHOSTTY_MAC_LAUNCH_SOURCE=cli \
                run_case ghostty launch 40 /Applications/Ghostty.app/Contents/MacOS/ghostty
        fi
    else
        printf 'OPENMAC_ABSENT ghostty-writable-install\n'
    fi
fi

word="$volume/apps/word/Microsoft Word.app/Contents/MacOS/Microsoft Word"
if [[ -x "$word" ]]; then
    run_case word launch 55 "$word" "$volume/word-proof.rtf"
fi

if [[ -x "$volume/claude" && -x "$volume/bun" && -r "$volume/claude-fixture.sh" ]]; then
    run_case claude version 45 "$volume/claude" --version
    run_case claude local-file-read 135 bash "$volume/claude-fixture.sh" "$volume"
fi

page="file://$volume/browser-proof.html"
firefox="$volume/apps/firefox/Firefox.app/Contents/MacOS/firefox"
chromium="$volume/apps/chromium/Chromium.app/Contents/MacOS/Chromium"
runner="$volume/run-unprivileged"
probe_browser() {
    local target=$1 binary=$2 home="$work/$1-home"
    [[ -x "$binary" ]] || return 0
    if [[ ! -x "$runner" ]]; then
        printf 'OPENMAC_ABSENT %s runner\n' "$target"
        return 0
    fi
    mkdir -m 0700 "$home" && chown nobody "$home" || return 1
    HOME="$home" run_case "$target" version 20 "$runner" "$binary" --version
    if HOME="$home" run_case "$target" render 100 "$runner" "$binary" \
            --headless --user-data-dir="$home/profile" --dump-dom "$page" &&
            grep -Fq 'id="openmac-result">42<' "$work/result"; then
        printf 'OPENMAC_WORKFLOW %s local-dom-and-javascript 42\n' "$target"
    fi
}

probe_browser chromium "$chromium"
chrome="$volume/apps/chrome/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing"
if [[ ! -x "$chrome" ]]; then
    chrome="$volume/apps/chrome/Google Chrome.app/Contents/MacOS/Google Chrome"
fi
probe_browser chrome "$chrome"

if [[ -x "$firefox" ]]; then
    mkdir -p "$work/firefox-home/profile" "$work/firefox-home/cache"
    # Use the framebuffer's software renderer and start the disposable profile at the test URL.
    cat >"$work/firefox-home/profile/user.js" <<'PREFERENCES'
user_pref("gfx.webrender.software", true);
user_pref("browser.aboutwelcome.enabled", false);
user_pref("browser.shell.checkDefaultBrowser", false);
user_pref("browser.startup.homepage_override.mstone", "ignore");
user_pref("browser.startup.page", 0);
user_pref("browser.newtabpage.enabled", false);
PREFERENCES
    export XDG_CACHE_HOME="$work/firefox-home/cache"
    firefoxPage="$page"
    if [[ -x "$volume/bun" && -r "$volume/firefox-serve-proof.js" ]]; then
        "$volume/bun" "$volume/firefox-serve-proof.js" "$volume/browser-proof.html" \
            "$work/firefox-port" "$work/firefox-proof-window" >"$work/firefox-server-log" 2>&1 &
        firefoxServer=$!
        for ((i=0; i<25; i++)); do
            [[ -s "$work/firefox-port" ]] && break
            kill -0 "$firefoxServer" 2>/dev/null || break
            sleep 1
        done
        if [[ -s "$work/firefox-port" ]]; then
            firefoxPage="http://127.0.0.1:$(cat "$work/firefox-port")/"
        else
            cat "$work/firefox-server-log"
        fi
    fi
    # This disposable guest's desktop session owns the Wayland socket.
    HOME="$work/firefox-home" run_case firefox version 20 "$firefox" --version
    printf '\nOPENMAC_BROWSER_FIXTURE %s\n' "$firefoxPage"
    HOME="$work/firefox-home" run_case firefox window 175 "$firefox" \
        --no-remote --profile "$work/firefox-home/profile" --new-window "$firefoxPage"
    if HOME="$work/firefox-home" run_case firefox render 150 "$firefox" \
            --headless --profile "$work/firefox-home/profile" --window-size 960,540 \
            --screenshot "$work/firefox-home/page.png" "$firefoxPage" &&
            [[ -s "$work/firefox-home/page.png" && -x "$volume/bun" && -r "$volume/encode-png.js" ]]; then
        "$volume/bun" "$volume/encode-png.js" "$work/firefox-home/page.png"
    fi
fi
printf 'OPENMAC_PROBE_COMPLETE\n'
