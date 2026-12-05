#!/bin/bash
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
export HOME=/var/root XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0
for ((i=0; i<100; ++i)); do
    [[ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]] && break
    sleep 1
done
[[ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]] || { echo PD_GHOSTTY_DESKTOP_NOT_READY; exit 90; }
export GHOSTTY_LOG=stderr GHOSTTY_MAC_LAUNCH_SOURCE=cli
echo PD_GHOSTTY_STOCK_LAUNCH
/Applications/Ghostty.app/Contents/MacOS/ghostty &
pid=$!
printf 'PD_GHOSTTY_PID=%s\n' "$pid"
seen=0
for ((i=0; i<105; ++i)); do
    kill -0 "$pid" 2>/dev/null || break
    if (( i>=3 && i%2==0 && !seen )) && [[ -x /pd/ghostty-window-query ]]; then
        if report=$(/pd/ghostty-window-query "$pid"); then
            printf '%s\n' "$report"
            echo PD_GHOSTTY_NATIVE_WINDOW_CANDIDATE
            seen=1
        fi
    fi
    sleep 1
done
if kill -0 "$pid" 2>/dev/null; then
    echo PD_GHOSTTY_PROCESS_ALIVE_90S
    kill -TERM "$pid"
fi
wait "$pid"
echo "PD_GHOSTTY_STOCK_EXIT=$?"
