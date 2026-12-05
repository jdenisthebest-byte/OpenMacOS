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
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/var/run/user/0}" WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-wayland-0}"
secs=0
while [ ! -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && [ "$secs" -lt 20 ]; do sleep 1; secs=$((secs+1)); done
if [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]; then run NativeSwiftUI /opt/pd-swift-appintents/swiftui-fixture; else echo "NativeSwiftUI: Wayland socket missing"; fi
run FoundationDurationUUID /opt/pd-probe/foundation-format-fixture
if [ -x /opt/pd-probe/spawn-fchdir-fixture ]; then
  run SpawnFchdir /opt/pd-probe/spawn-fchdir-fixture
fi
if [ -x /opt/pd-probe/vector-fixture ]; then
  run VectorIO /opt/pd-probe/vector-fixture
fi
if [ -x /opt/pd-probe/appintents-localized-fixture ]; then
  run LocalizedAppIntents /opt/pd-probe/appintents-localized-fixture
fi
if [ -x /opt/pd-probe/appkit-scroll-fixture ]; then
  run AppKitLiveScroll /opt/pd-probe/appkit-scroll-fixture
fi
if [ -x /opt/pd-probe/appkit-tabs-fixture ]; then
  run AppKitWindowTabs /opt/pd-probe/appkit-tabs-fixture
fi
if [ -x /opt/pd-probe/coretransferable-native-fixture ]; then
  run CoreTransferableNative /opt/pd-probe/coretransferable-native-fixture
fi
if [ -x /opt/pd-probe/appservices-ax-fixture ]; then
  run ApplicationServicesAX /opt/pd-probe/appservices-ax-fixture
fi
if [ -x /opt/pd-probe/appservices-dock-fixture ]; then
  run ApplicationServicesDock /opt/pd-probe/appservices-dock-fixture
fi
if [ -x /opt/pd-probe/core-url-fixture ]; then
  run CoreFoundationURLKeys /opt/pd-probe/core-url-fixture
fi
if [ -x /opt/pd-probe/gamma-gray-fixture ]; then
  run CoreGraphicsGammaGray /opt/pd-probe/gamma-gray-fixture
fi
echo "Ghostty is tested unchanged; later missing frameworks may mask unresolved imports."
run OriginalGhostty /usr/bin/pd-app run /opt/pd-probe/Ghostty.app
if [ -x /opt/pd-probe/cloudkit-compat-fixture ]; then
  run CloudKitLocal /opt/pd-probe/cloudkit-compat-fixture
fi
if [ -x /opt/pd-probe/sqlite-dylib-fixture ]; then
  run SQLiteDylib /opt/pd-probe/sqlite-dylib-fixture
fi
if [ -x /opt/pd-probe/observation-fixture ]; then
  run SwiftObservation /opt/pd-probe/observation-fixture
  run OriginalNetNewsWire /usr/bin/pd-app run /opt/pd-probe/NetNewsWire.app
fi
echo PD_SWIFT_APPINTENTS_VM_END
sync
cat /var/log/pd-swift-appintents.log >/dev/console 2>/dev/null
