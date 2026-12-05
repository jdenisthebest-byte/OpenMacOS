#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source ../../toolchain.env
target=x86_64-apple-macosx13.3
co="$PD_LAB/combine-checkpoint/Combine"
swift=(-target "$target" -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES" -module-cache-path cache -I . -I "$co/build-darwin" -I "$co/build-source/COpenCombineHelpers" -Xcc -isystem -Xcc "$("$CLANG" -print-resource-dir)/include" -swift-version 6 -O)
ld=(-arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -syslibroot "$PD_SDKROOT")
libs=("$PD_SWIFT_LIBDIR/libswiftDispatch.dylib" "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$co/build-darwin/Combine" -lobjc -lSystem)
"$CLANG" -target "$target" -c WorkItem.s -o WorkItem.o
"$SWIFTC" "${swift[@]}" -module-name Dispatch -parse-as-library -enable-library-evolution -emit-object -emit-module -emit-module-path Dispatch.swiftmodule -o QueueScheduler.o QueueScheduler.swift
"$LD64" "${ld[@]}" -dylib -install_name /usr/lib/swift/libswiftDispatchPD.dylib -o libswiftDispatchPD.dylib WorkItem.o QueueScheduler.o "${libs[@]}"
python3 "$PD_LAB/PureDarwin-App-Compatibility-0.9-Update/Source/Sources/append-reexport.py" "$PD_SWIFT_LIBDIR/libswiftDispatch.dylib" libswiftDispatch.dylib 964dab80d13daa477416844ac7c4e4ff15b46f995235a2a307478ee9c42b3360 /usr/lib/swift/libswiftDispatch.dylib /usr/lib/swift/libswiftDispatchPD.dylib
"$SWIFTC" "${swift[@]}" -emit-object -o SchedulerFixture.o SchedulerFixture.swift
"$LD64" "${ld[@]}" -o scheduler-fixture SchedulerFixture.o libswiftDispatchPD.dylib "${libs[@]}"
"$CLANG" -target "$target" -c WorkItemFixture.s -o WorkItemFixtureAsm.o
"$CLANG" -target "$target" -isysroot "$PD_SDKROOT" -fblocks -c WorkItemFixture.c -o WorkItemFixture.o
"$LD64" "${ld[@]}" -o work-item-fixture WorkItemFixture.o WorkItemFixtureAsm.o libswiftDispatchPD.dylib "${libs[@]}"
