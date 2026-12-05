# PureDarwin local CloudKit compatibility prototype

This is an independently written x86-64 Mach-O prototype for the PureDarwin 26.5 guest. It targets the CloudKit load/install name observed in the original Intel NetNewsWire 7.2.1 bundle, and links to the actual PureDarwin Objective-C, Foundation, CoreFoundation and system libraries. It does not use Apple CloudKit binaries, connect to iCloud, spoof account availability, or silently succeed at a cloud write.

## Implemented behavior

- Local record and zone identifiers with equality, stable-in-process hashing and immutable copies; record fields and references; local query descriptor.
- Local subscription and notification metadata with copy isolation; zone change configuration storage and copy.
- Scoped database handles. The account callback reports no signed-in account. Cloud record read/write/delete, zone/subscription saves, and user-record lookup call completion with an explicit CloudKit authentication error; no internet request is made.
- Export audit against the exact application's x86-64 Mach-O: 1/1 direct main executable CloudKit import, 17/22 bundled Account framework imports match by symbol name. Details in ABI-RESULT.txt. The five missing imports are cloud operations, remote notifications, and opaque server change tokens; fake stand-ins are deliberately not provided. Symbol count is not a method or ABI guarantee.

## Build and test

Set SDKROOT to an extracted PureDarwin 26.5 filesystem containing the x86-64 dylibs; set CLANG and LD64 to Clang and ld64.lld paths if not already on PATH. Run:

```sh
SDKROOT=/path/to/extracted/puredarwin ./build.sh build-next
LLVM_NM=llvm-nm ./abi-audit.sh /path/to/NetNewsWire.app build-next/CloudKit.framework/Versions/A/CloudKit
```

For testing in a disposable PureDarwin guest, stage the compiled dylib at the observed absolute install name `/System/Library/Frameworks/CloudKit.framework/Versions/A/CloudKit` and the executable smoke fixture at a new executable path. The fixture exercises fields, identifier equality/hash, references, subscription values, configuration copies and callback rejection. It prints PASS only after those checks succeed. The Linux host compile/link and audit are not proof of guest runtime. Do not publish this alone as a fix for the original app; a complete test must launch it and exercise a local feed open/read/star/reopen workflow, independent of iCloud sync.

Reference interfaces: [Apple CKContainer](https://developer.apple.com/documentation/cloudkit/ckcontainer), [CKRecord](https://developer.apple.com/documentation/cloudkit/ckrecord), and [CKRecordZoneSubscription](https://developer.apple.com/documentation/cloudkit/ckrecordzonesubscription). The exact app surfaces were observed in the original [NetNewsWire 7.2.1 release](https://github.com/Ranchero-Software/NetNewsWire/releases/tag/mac-7.2.1).

For phase diagnostics in a disposable VM, build with `SMOKE_CFLAGS=-DPD_CK_TRACE BUILD_TRIAGER=1` and a distinct output directory. Run the resulting `cloudkit-triager` without arguments to verify it can enter main, with `class` to isolate the Objective-C runtime and constants, and with `dispatch` to isolate asynchronous blocks.
The linker diagnostic switch `LD64_FLAGS=-no_fixup_chains` emits legacy dyld binding commands. Build all three artifacts together if comparing linker formats.
