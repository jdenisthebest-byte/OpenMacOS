#!/bin/bash
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
export HOME=/var/root XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0
for ((i=0; i<100; ++i)); do
    [[ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]] && break
    sleep 1
done
[[ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]] || { echo PD_GHOSTTY_DESKTOP_NOT_READY; exit 90; }
echo PD_GHOSTTY_STOCK_LAUNCH
/Applications/Ghostty.app/Contents/MacOS/ghostty &
pid=$!
for ((i=0; i<90; ++i)); do
    kill -0 "$pid" 2>/dev/null || break
    sleep 1
done
if kill -0 "$pid" 2>/dev/null; then
    echo PD_GHOSTTY_PROCESS_ALIVE_90S
    kill -TERM "$pid"
fi
wait "$pid"
echo "PD_GHOSTTY_STOCK_EXIT=$?"
