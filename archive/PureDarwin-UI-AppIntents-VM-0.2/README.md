# PureDarwin UI + Local Intents development build

This is an opt-in compatibility prototype for **source ports**, tested against PureDarwin 26.5 build 25F74. It is not a replacement for Apple’s SwiftUI or AppIntents frameworks, an installation image, or a fix that launches unmodified Ghostty. No Apple framework binaries are included.

- **PDSwiftUI:** An AppKit-backed view tree, nested stacks, a text field, Update button, and state-driven output. Its Swift 6 result builder and Swift-to-C bridge passed on Linux. The separate compiled AppKit application passed in the PureDarwin guest.
- **PDAppIntents:** A dynamically linked, in-process local intent dispatcher. Validates action names, typed arguments, activation, cancellation and results. No Apple Shortcuts, system registration, iCloud, subprocesses, or background execution. Swift 6-to-C interop passed on Linux; the Intel C fixture passed in PureDarwin.
- **Integration:** A window sends the Update button action through the same dynamically linked intent library. The self-test checks that a missing activation cannot mutate state, rejects a blank submission, and checks that two accepted submissions update the actual AppKit output field. The AppKit action is dispatched programmatically in the VM; this is not a manual keyboard/mouse test on the Acer.

## Run the integrated fixture

In a disposable PureDarwin Argon session, copy the two files below **into the same directory**. The fixture resolves the dylib beside its executable. Do not copy it into Apple’s framework paths.

```sh
cd VM-probe
chmod +x pd-ui-intent-fixture
./pd-ui-intent-fixture --self-test
./pd-ui-intent-fixture
```

The second command opens the interactive window. Build sources and separate host tests are in `SwiftUI`, `AppIntents`, and `Integration`. To rebuild the Intel Mach-O fixture on a host, set `PD_CLANG`, `PD_LD64` and `PD_SYSROOT` to your Clang, Mach-O lld and matching PureDarwin sysroot, then run `Integration/build-ui-intent.sh`. The compiler, SDK and PureDarwin disk are not bundled.

## Unchanged Mac apps

Ghostty 1.4.0 still needs real binary-compatible AppIntents and SwiftUI. The targeted audit counted 191 AppIntents imports and 716 SwiftUI imports in its Intel executable. They include Swift metadata, not just function calls. The VM still reports AppIntents as its first fatal loader error. The host Swift compiler could build the portable bridge tests but could not load the Swift standard library for the Intel Darwin target using this toolchain and sysroot. Copying renamed libraries or adding no-op exports would not fix those dependencies.

The earlier **CloudKit** experiment is included as source, not as an installable system shim. In VM testing it loaded far enough for NetNewsWire to move on to missing CoreSpotlight, but the independent record/zone test crashed. Apple account services and iCloud are not supported. Do not deploy it to a regular install. See the VM logs for details.
