#!/bin/sh
exec > /var/log/pd-app-probe.log 2>&1
echo "PD_APP_PROBE_BEGIN"
sw_vers
cd /opt/pd-probe || exit 1
for app in Ghostty NetNewsWire; do
    if [ "$app" = Ghostty ]; then bin=ghostty; else bin=NetNewsWire; fi
    echo "=== DOCTOR $app ==="
    /usr/bin/pd-app-doctor "$PWD/$app.app"
    echo "DOCTOR_STATUS $?"
    /usr/bin/pd-app check "$PWD/$app.app"
    echo "CHECK_STATUS $?"
    echo "=== LAUNCH $app ==="
    /usr/bin/pd-app run "$PWD/$app.app" &
    pid=$!
    i=0
    while kill -0 "$pid" 2>/dev/null && [ "$i" -lt 10 ]; do
        sleep 1
        i=$((i+1))
    done
    if kill -0 "$pid" 2>/dev/null; then
        echo "LAUNCH_ALIVE_AFTER_10S (not GUI proof)"
        kill "$pid"
    fi
    wait "$pid"
    echo "LAUNCH_STATUS $?"
done
echo "PD_APP_PROBE_DONE"
cat /var/log/pd-app-probe.log > /dev/console 2>/dev/null
sync
