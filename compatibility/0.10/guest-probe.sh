#!/bin/bash
export PATH=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
export LC_ALL=C SHELL=/bin/bash
export HOME=/var/root XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0
volume=/Volumes/OpenMacLab
work=$(mktemp -d /tmp/openmac-probe.XXXXXX) || exit 1
trap 'rm -rf "$work"' EXIT
for ((i=0; i<70; i++)); do
    [[ -r "$volume/browser-proof.html" ]] && break
    sleep 1
done
printf '\nOPENMAC_PROBE_START\n'
printf 'OPENMAC_SYSTEM %s\n' "$(uname -smr)"

run_case() {
    local name=$1 operation=$2 limit=$3 pid code=0 second
    shift 3
    printf 'OPENMAC_TEST %s %s\n' "$name" "$operation"
    "$@" >"$work/result" 2>&1 &
    pid=$!
    for ((second=0; second<limit; second++)); do
        kill -0 "$pid" 2>/dev/null || break
        sleep 1
    done
    if kill -0 "$pid" 2>/dev/null; then
        kill -TERM "$pid" 2>/dev/null
        sleep 1
        kill -KILL "$pid" 2>/dev/null
        code=124
        wait "$pid" 2>/dev/null
    else
        wait "$pid" || code=$?
    fi
    head -30 "$work/result"
    printf '\nOPENMAC_RESULT %s %s %d\n' "$name" "$operation" "$code"
    return "$code"
}

check_firefox() {
    [ "$(od -An -t x1 -N8 "$work/firefox.png" | tr -d ' \n')" = '89504e470d0a1a0a' ]
}

if [[ -r "$volume/browser-proof.html" ]]; then
    printf 'OPENMAC_VOLUME_MOUNTED\n'
    if [[ -x "$volume/runtime-fixture" ]]; then
        run_case runtime native-fixture 15 "$volume/runtime-fixture"
    fi
    page="file://$volume/browser-proof.html"
    firefox="$volume/apps/firefox/Firefox.app/Contents/MacOS/firefox"
    chromium="$volume/apps/chromium/Chromium.app/Contents/MacOS/Chromium"
    if [[ -x "$firefox" ]]; then
        mkdir -p "$work/firefox-profile"
        run_case firefox version 12 "$firefox" --version
        if [[ -r "$volume/firefox-window-test" ]]; then
            mkdir -p "$work/firefox-window-profile"
            run_case firefox window-start 22 "$firefox" --new-instance --profile "$work/firefox-window-profile" "$page"
        fi
        if run_case firefox html-render 40 "$firefox" --headless --profile "$work/firefox-profile" \
                --window-size 960,540 --screenshot "$work/firefox.png" "$page" && check_firefox; then
            printf 'OPENMAC_WORKFLOW firefox local-page-png %s bytes\n' "$(wc -c < "$work/firefox.png")"
            if command -v base64 >/dev/null; then
                printf 'OPENMAC_PNG firefox '
                base64 <"$work/firefox.png" | tr -d '\r\n'
                printf '\n'
            fi
        fi
    fi
    if [[ -x "$chromium" ]]; then
        export OPENMAC_CHROMIUM="$chromium" OPENMAC_PAGE="$page"
        export OPENMAC_CHROMIUM_HOME="$work/chromium-home"
        mkdir -p "$OPENMAC_CHROMIUM_HOME"
        chmod 0755 "$work"
        chown nobody "$OPENMAC_CHROMIUM_HOME"
        run_case chromium version 12 "$chromium" --version
        if [[ -x "$volume/run-unprivileged" ]]; then
            if HOME="$OPENMAC_CHROMIUM_HOME" run_case chromium html-dom 40 "$volume/run-unprivileged" \
                    "$OPENMAC_CHROMIUM" --headless --user-data-dir="$OPENMAC_CHROMIUM_HOME/profile" \
                    --dump-dom "$OPENMAC_PAGE" && grep -Fq 'id="openmac-result">42<' "$work/result"; then
                printf 'OPENMAC_WORKFLOW chromium local-dom-and-javascript 42\n'
            fi
        else
            printf 'OPENMAC_ABSENT chromium-unprivileged-runner\n'
        fi
    fi
else
    printf 'OPENMAC_ABSENT fixtures-volume\n'
    mount
fi

printf 'OpenMac compression fixture\n' >"$work/input"
export OPENMAC_TEST_WORK="$work"
for name in bzip2 gzip curl hdiutil sudo; do
    tool=$(command -v "$name")
    if [[ -z "$tool" ]]; then printf 'OPENMAC_ABSENT %s\n' "$name"; continue; fi
    case "$name" in
        bzip2|gzip)
            if [[ "$name" == bzip2 ]]; then
                run_case bzip2 version 8 "$tool" --help
            else
                run_case gzip version 8 "$tool" --version
            fi
            run_case "$name" roundtrip 10 bash -o pipefail -c \
                '"$1" -c "$OPENMAC_TEST_WORK/input" | "$1" -dc | cmp "$OPENMAC_TEST_WORK/input" -' bash "$tool"
            ;;
        curl)
            run_case curl version 8 "$tool" --version
            run_case curl local-file 10 bash -o pipefail -c \
                '"$1" --fail --silent --show-error "file://$OPENMAC_TEST_WORK/input" | cmp "$OPENMAC_TEST_WORK/input" -' bash "$tool"
            ;;
        hdiutil) run_case hdiutil info 10 "$tool" info ;;
        sudo) run_case sudo version 8 "$tool" --version ;;
    esac
done
tar=$(command -v bsdtar || command -v tar)
if [[ -n "$tar" ]]; then
    run_case tar version 8 "$tar" --version
    run_case tar roundtrip 12 bash -o pipefail -c \
        'cd "$OPENMAC_TEST_WORK" && "$1" -cf fixture.tar input && "$1" -xOf fixture.tar input | cmp input -' bash "$tar"
else
    printf 'OPENMAC_ABSENT tar\n'
fi
run_case network-cmds loopback 15 bash -e -c \
    'ifconfig lo0; ping -c 1 127.0.0.1; netstat -rn; route -n get 127.0.0.1; arp -an'
for tool in ifconfig ping netstat route arp; do
    if ! command -v "$tool" >/dev/null; then continue; fi
    case "$tool" in
        ifconfig) run_case "$tool" loopback-interface 8 "$tool" lo0 ;;
        ping) run_case "$tool" loopback-icmp 8 "$tool" -c 1 127.0.0.1 ;;
        netstat) run_case "$tool" routing-table 8 "$tool" -rn ;;
        route) run_case "$tool" route-lookup 8 "$tool" -n get 127.0.0.1 ;;
        arp) run_case "$tool" neighbor-table 8 "$tool" -an ;;
    esac
done
if [[ -x "$volume/cli/ping" ]]; then
    run_case network-cmds native-ping 16 "$volume/cli/ping" -c 1 127.0.0.1
fi

if [[ -d "$volume/cli" ]]; then
    printf 'package=compatibility\n' >"$work/match.txt"
    for name in bun deno fd gh go jq node ripgrep codex claude-code opencode homebrew tailscale; do
        tool="$volume/cli/$name"
        command=--version
        limit=12
        case "$name" in
            go) tool="$volume/cli/go-toolchain/bin/go"; command=version ;;
            homebrew) tool="$volume/cli/brew/bin/brew" ;;
            tailscale) command=version ;;
            claude-code|opencode) limit=40 ;;
        esac
        if [[ ! -x "$tool" ]]; then printf 'OPENMAC_ABSENT %s\n' "$name"; continue; fi
        run_case "$name" version "$limit" "$tool" "$command" || continue
        case "$name" in
            bun|node)
                run_case "$name" javascript 15 bash -o pipefail -c '"$1" -e "console.log(6*7)" | grep -x 42' bash "$tool"
                ;;
            deno)
                run_case deno javascript 24 bash -o pipefail -c \
                    'DENO_DIR="$OPENMAC_TEST_WORK/deno-cache" DENO_NO_UPDATE_CHECK=1 "$1" eval "console.log(6*7)" | grep -x 42' bash "$tool"
                ;;
            fd) run_case fd find-local-file 12 bash -o pipefail -c '"$1" -F match.txt "$OPENMAC_TEST_WORK" | grep -F match.txt' bash "$tool" ;;
            ripgrep) run_case ripgrep search-local-file 12 "$tool" '^package=compatibility$' "$work/match.txt" ;;
            jq) run_case jq evaluate-json 12 "$tool" -en '({left:6,right:7} | .left*.right) == 42' ;;
            gh) run_case gh shell-completion 15 "$tool" completion --shell bash ;;
            go)
                printf 'package main\nfunc main() { println(6 * 7) }\n' >"$work/main.go"
                run_case go compile-object 35 bash -e -c \
                    'GOTOOLCHAIN=local "$1" tool compile -o "$OPENMAC_TEST_WORK/main.o" "$OPENMAC_TEST_WORK/main.go"; test -s "$OPENMAC_TEST_WORK/main.o"' bash "$tool"
                ;;
            codex|claude-code|opencode) run_case "$name" help 15 "$tool" --help ;;
        esac
    done
fi

if [[ -r "$volume/gui-programs.tsv" ]]; then
    for ((i=0; i<20; i++)); do
        [[ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]] && break
        sleep 1
    done
    keka="$volume/apps/keka/Keka.app/Contents/MacOS/keka7zz"
    if [[ -x "$keka" ]]; then
        run_case keka archive-roundtrip 25 bash -e -c \
            'cd "$OPENMAC_TEST_WORK"; "$1" a -tzip keka-fixture.zip input; "$1" x -oextracted keka-fixture.zip; cmp input extracted/input' bash "$keka"
    fi
    vim="$volume/apps/macvim/MacVim.app/Contents/MacOS/Vim"
    if [[ -x "$vim" ]]; then
        run_case macvim edit-local-file 20 bash -e -c \
            'cd "$OPENMAC_TEST_WORK"; cp input vim-fixture.txt; "$1" -Nu NONE -i NONE -n -es vim-fixture.txt -c "normal! GyyP" -c "wq"; test "$(wc -l < vim-fixture.txt)" -eq 2' bash "$vim"
    fi
    while IFS=$'\t' read -r name relative; do
        [[ "$relative" == apps/* && "$relative" != *..* && -x "$volume/$relative" ]] || continue
        if [[ "$name" == itsycal-0.15.15 ]]; then
            app_path=${relative%/Contents/MacOS/*}
            target="/Applications/${app_path##*/}"
            if [[ -e "$target" ]] || ! cp -pPR "$volume/$app_path" /Applications/; then
                printf 'OPENMAC_ABSENT %s-writable-install\n' "$name"
                continue
            fi
            run_case "$name" start 18 "$target/Contents/MacOS/${relative##*/}"
        else
            run_case "$name" start 14 "$volume/$relative"
        fi
    done <"$volume/gui-programs.tsv"
fi
printf 'OPENMAC_PROBE_COMPLETE\n'
