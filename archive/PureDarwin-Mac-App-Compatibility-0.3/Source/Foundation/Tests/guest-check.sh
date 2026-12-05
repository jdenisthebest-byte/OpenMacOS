#!/bin/sh
exec >/var/log/pd-swift-appintents.log 2>&1
echo PD_SWIFT_APPINTENTS_VM_BEGIN
sw_vers
run() {
 name=$1; shift; echo "=== $name ==="
 "$@" &
 pid=$!
 secs=0
 while kill -0 "$pid" 2>/dev/null && [ "$secs" -lt 20 ]; do sleep 1; secs=$((secs+1)); done
 if kill -0 "$pid" 2>/dev/null; then echo PROBE_TIMEOUT; kill -KILL "$pid" 2>/dev/null; fi
 wait "$pid"
 echo "EXIT $?"
}
run SwiftTypedResults /opt/pd-swift-appintents/probe
run SwiftParametersAndQueries /opt/pd-swift-appintents/expanded
run SwiftCombinePipeline /opt/pd-swift-appintents/combine-pipeline
run SwiftCoreTransferable /opt/pd-swift-appintents/transfer-fixture
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/var/run/user/0}" WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-wayland-0}"
secs=0
while [ ! -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && [ "$secs" -lt 45 ]; do sleep 1; secs=$((secs+1)); done
if [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]; then run NativeSwiftUI /opt/pd-swift-appintents/swiftui-fixture; else echo "NativeSwiftUI: Wayland socket missing"; fi
run SwiftSystemFilePath /opt/pd-swift-appintents/system-fixture
run SwiftUTType /opt/pd-swift-appintents/uttype-fixture
run SwiftRegex /opt/pd-swift-appintents/regex-fixture
run SwiftAppKitBeep /opt/pd-swift-appintents/swiftappkit-fixture
run SwiftAppKitMain /opt/pd-swift-appintents/swiftappkit-fixture --application-main
run SwiftOSLogging /opt/pd-swift-appintents/swiftos-fixture
run SwiftCoreGraphics /opt/pd-swift-appintents/swiftcg-fixture
run SparkleSecurity /opt/pd-probe/security-fixture
run SparkleWebKitRules /opt/pd-probe/webkit-rule-fixture
run FoundationDurationUUID /opt/pd-probe/foundation-format-fixture
echo "Ghostty is tested unchanged; later missing frameworks may mask unresolved imports."
run OriginalGhostty /usr/bin/pd-app run /opt/pd-probe/Ghostty.app
echo PD_SWIFT_APPINTENTS_VM_END
sync
cat /var/log/pd-swift-appintents.log >/dev/console 2>/dev/null
