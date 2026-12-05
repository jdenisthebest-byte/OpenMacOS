#!/bin/sh
# Pass this as an Argon session client in a disposable network-disabled test image.
exec >/var/log/pd-frameworks-probe.log 2>&1
echo PD_FRAMEWORKS_BEGIN
sw_vers
cd /opt/pd-frameworks || exit 1
run_test() {
    name=$1; shift
    echo "=== FIXTURE $name ==="
    if [ ! -x "./$1" ]; then
        echo 'FIXTURE_NOT_STAGED'; return
    fi
    cmd=$1; shift
    "./$cmd" "$@"
    echo "FIXTURE_STATUS $?"
}

run_test DarwinTarget smoke
run_test CloudKitLoader cloudkit-triager
run_test CloudKitClass cloudkit-triager class
run_test CloudKitDispatch cloudkit-triager dispatch
run_test CloudKit cloudkit-smoke
run_test AppIntents local_intents_probe
run_test SwiftUI pd-swiftui-fixture --self-test
run_test SwiftUIAndAppIntents pd-ui-intent-fixture --self-test
for app in NetNewsWire Ghostty; do
    echo "=== ORIGINAL APP $app ==="
    /usr/bin/pd-app check "/opt/pd-probe/$app.app"
    echo "CHECK_STATUS $?"
    /usr/bin/pd-app run "/opt/pd-probe/$app.app" &
    pid=$!
    i=0
    while kill -0 "$pid" 2>/dev/null && [ "$i" -lt 10 ]; do
        sleep 1
        i=$((i+1))
    done
    if kill -0 "$pid" 2>/dev/null; then
        echo "ALIVE_AFTER_10S (not GUI proof)"
        kill "$pid" 2>/dev/null
    fi
    wait "$pid"
    echo "LAUNCH_STATUS $?"
done
echo PD_FRAMEWORKS_END
sync
cat /var/log/pd-frameworks-probe.log >/dev/console 2>/dev/null

if [ -x /sbin/shutdown ]; then /sbin/shutdown -h now; fi
