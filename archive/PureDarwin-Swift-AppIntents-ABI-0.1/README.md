# Swift AppIntents ABI checkpoint for Intel PureDarwin

This is an experimental Swift module named `AppIntents` with the original framework install name, written in Swift and compiled to x86-64 Mach-O. It is **not a drop-in replacement**. Do not install the candidate over a real framework or onto a daily-use boot drive. The binaries in `VM-only` are for a disposable PureDarwin test disk; no Apple framework or Swift runtime binaries are bundled.

## What the implementation does

- Performs foreground/background mode set operations locally. It does not schedule background work.
- Returns typed results and passes AppIntents-style value and result protocols through generics.
- Distinguishes returning no value from returning an optional value explicitly set to nil.
- Exercises String (including Unicode), Bool arrays, integer, optional and default resolver behavior.

The compiler generated the Swift symbols normally. There are no symbol aliases or empty exports standing in for unimplemented APIs.

## Original Ghostty gate

The original Intel executable from Ghostty 1.4.0 imports 191 distinct names from AppIntents. In this Mach-O candidate’s export trie, **26 names match, and 165 names are still missing**. Of the names matched, 21 are strong references; 144 strong references are still missing. This is a name comparison, not proof that Apple's types, metadata, witness table layouts, and behavior match. See `Evidence/ghostty-darwin-export-check.json`.

## Rebuild

`test-linux.sh` runs the same behavior fixture on Linux via a separately compiled Swift library.

`build-darwin.sh` needs a Swift 6.0.3 host compiler, Mach-O lld, the matching PureDarwin sysroot, and the guest’s `libswiftCore.dylib`. Set:

- `SWIFTC`: executable of the host Swift compiler.
- `SWIFT_DARWIN_RESOURCES`: `usr/lib/swift` from the official [Swift 6.0.3 macOS toolchain](https://www.swift.org/install/macos/).
- `PD_SDKROOT`: the build-matching PureDarwin SDK/sysroot.
- `PD_SWIFT_CORE`: `libswiftCore.dylib` from that PureDarwin guest. This is the library the VM actually uses.
- `LD64`: executable of Mach-O lld.

The official open-source Swift toolchain archive used for compiler resource files had observed SHA-256 `764c3d5ba27473494206278c27d1bb0fdc3a8bca35ed902ed030f6699904e903`. On Linux, its XAR package contains a gzip-compressed cpio payload; extract only the Swift compiler resources. The toolchain and its resources are not in this release. The repeated cross-build produced byte-identical Mach-O files.

The VM-only fixture tests this module, not an app compiled against Apple’s complete framework. Future compatibility work should add and verify the required `AppIntent`, entity/query, parameter and resolver metadata and implementations against the original binaries. Separate dependencies such as Combine and SwiftUI still need their own implementations.

## Verified on PureDarwin

In the offline x86-64 VM (PureDarwin 26.5 build 25F74), the native test linked against the experimental module and stock guest Swift runtime, printed `PD_SWIFT_APPINTENTS_TYPED_RESULTS_PASS`, and exited 0. On that same disposable disk, unchanged Ghostty progressed past the **missing AppIntents file** error, then aborted on missing **Combine** before a window. The loader can report a missing downstream framework before it attempts to bind all AppIntents imports. This result does not override the failing export audit. No physical Acer test or production install occurred.
