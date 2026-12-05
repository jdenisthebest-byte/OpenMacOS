# Swift AppIntents for PureDarwin: ABI checkpoint 0.3

This is the next build of the native Swift `AppIntents` experiment for Intel PureDarwin. It extends the previous value/result subset with real typed parameters, parameter summaries and projections, display metadata, entity/enum support, async query and options behavior, and local intent execution. It is **not an Apple-compatible production framework**. Do not replace any regular framework with the development binary. No Apple framework binaries are included.

## Original Ghostty import audit

| Original Ghostty 1.4.0 x86-64 | Previous | This build |
| --- | ---: | ---: |
| AppIntents imports whose names appear in the provider | 26 | 164 |
| Missing import names | 165 | 27 |

The advance includes 120 additional strong imports and 18 additional weak imports. The remaining 27 consist of **24 strong** and **3 weak** imports. These are compiler-generated symbols from implemented Swift types and functions; not empty aliases. A symbol-name match alone does not prove that Apple’s protocol witness tables, exact type layouts, Foundation types or behavior match. Find the original x86-64 import lists, the export-gate outcome, and the remaining linker names in `Evidence`.

Important gaps include Foundation `LocalizedStringResource` signatures for titles and parameters, `URL`/data/UUID interoperability, and some compiler-emitted metadata and constant-parameter signatures. This build uses plain String for local intent titles and never claims to supply Apple’s localized-resource API. The encoded image and typed file payloads are local models. The local execution entry requires activation, executes allowed in-process intents, and rejects policies requiring an unavailable platform authentication service. It does not start OS extensions, sign into Apple services, or provide Shortcuts discovery.

Original Ghostty is not usable. With the candidate image path installed only in a disposable VM, the loader’s first reported missing framework remains **Combine**; it can fail there before it checks all AppIntents bindings. SwiftUI and other missing frameworks remain independent work.

## Test and rebuild

- `test-linux.sh`: builds the Swift module and tests typed results, parameter summaries, entity queries and authorized local execution on Linux.
- `build-darwin.sh`: needs `SWIFTC` (Swift 6.0.3 host compiler), `LD64` (Mach-O lld), `SWIFT_DARWIN_RESOURCES` (the matching official macOS toolchain's `usr/lib/swift` resource directory), `PD_SDKROOT` (PureDarwin SDK), and `PD_SWIFT_CORE` / `PD_SWIFT_CONCURRENCY` (the stock PureDarwin guest dylibs). These runtime and toolchain inputs are not redistributed.
- `VM-only`: the real experimental Mach-O framework executable and two fixture executables. Only use on a disposable clone. The fixtures are linked to the framework’s system-path install name and are not a distributable application.
- `abi-gate.py`: read-only import-vs-export audit. Exit status 2 reports names not matched; it does not mean the binary was launched. Give it the unchanged Ghostty executable and this candidate Mach-O.

The public behavior reference is [Apple’s App Intents documentation](https://developer.apple.com/documentation/appintents). This project’s own implementation uses the [open Swift toolchain](https://www.swift.org/install/macos/) and stock PureDarwin Swift runtime.

## Measured guest result

In the offline PureDarwin 26.5 build 25F74 x86-64 VM, the original typed-value regression and the expanded asynchronous parameter/query test exited 0. The expanded fixture also ran an authorized intent, rejected an unactivated one and refused to run a protected intent without an authentication service. The original Ghostty binary aborted at the missing Combine image and showed no window. The three candidate Mach-O files were byte-identical on rebuild. Nothing was installed on physical hardware.
