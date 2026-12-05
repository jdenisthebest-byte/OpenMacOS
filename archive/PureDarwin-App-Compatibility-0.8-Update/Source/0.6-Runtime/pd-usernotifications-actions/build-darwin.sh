#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
o="$PWD/build-darwin"
mkdir -p "$o"
primary="$PWD/upstream/GuestNotifications"
python3 add-reexport.py "$primary" "$o/UserNotifications"
compile() { "$CLANG" -target x86_64-apple-macosx13.3 -isysroot "$PD_SDKROOT" -O2 -fobjc-arc -fblocks -Wall -Wextra -Werror "$@"; }
link() { "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT" "$@" -lobjc -lSystem "$PD_SDKROOT/usr/lib/libFoundation.dylib"; }
compile -c Sources/NotificationActions.m -o "$o/actions.o"
link -dylib -install_name /usr/lib/libPDNotificationActions.dylib -compatibility_version 1.0 -current_version 1.0  -o "$o/libPDNotificationActions.dylib" "$o/actions.o" "$primary"
compile -c Tests/ActionFixture.m -o "$o/fixture.o"
link -o "$o/fixture" "$o/fixture.o" "$o/libPDNotificationActions.dylib" "$primary"
