# PureDarwin Swift CoreTransferable checkpoint

This is a real Intel Swift implementation of a local typed-transfer subset. It is not a full replacement for Apple's CoreTransferable and is only for an isolated PureDarwin test VM. It does not replace any framework on the Acer or contain Apple framework binaries.

## What it does

A source app defines a `Transferable` whose `DataRepresentation` exports and imports bytes with a validated content identifier. The local provider executes the representation's async closures in-process. Tested behavior covers a Unicode round trip, rejecting the wrong content type, rejecting oversize data, malformed UTF-8, empty payloads and canceling before the factory runs. The configured size limit rejects data; it does not cap arbitrary allocation inside a caller's encoder. It does not register with a real OS pasteboard or file/drag-and-drop service.

## Ghostty ABI boundary

Unchanged Ghostty 1.4.0 for Intel has 10 strong CoreTransferable imports in its chained binding table. The built Mach-O supplies 7 exact export **names**. This includes compiler-generated Swift protocol and representation metadata. A name match does not establish Apple's type/witness layout compatibility.

The three missing imports are the initializer that accepts Apple Swift `Foundation.Data` and Swift `UniformTypeIdentifiers.UTType`, and two `NSItemProvider` extensions: register and loadTransferable. The stock guest library exports NSProgress but not NSItemProvider. The local typed byte/provider APIs in this package are deliberate alternatives, not aliases for those types. See `Evidence/remaining-3-imports.tsv`.

## Rebuild and test

See the [public Core Transferable API](https://developer.apple.com/documentation/coretransferable/transferable) for the protocol concepts. The implementation is independent Swift source.

Run `test-linux.sh` with Swift 6 to test the local behavior on Linux. Run `build-darwin.sh` with these environment variables to cross-compile:
- `SWIFTC`: native Swift 6.0.3 compiler on the build host.
- `LD64`: Mach-O lld.
- `PD_SDKROOT`: matching PureDarwin sysroot.
- `PD_SWIFT_LIBDIR`: containing the stock guest Swift Core and Concurrency dylibs.
- `SWIFT_DARWIN_RESOURCES`: standard-library compiler resources from the official Swift 6.0.3 macOS toolchain.

The fixture executable in `VM-only` was designed to link to the candidate installed on a **disposable clone** at the CoreTransferable framework path; do not copy it over a normal system framework. The original-app test uses the previously tested experimental Combine and AppIntents builds and the original Ghostty app, not files repackaged here.

## Verified guest result

The native async transfer fixture exited 0 on offline PureDarwin 26.5 build 25F74 x86-64 QEMU, using the stock guest Swift runtime. Prior AppIntents and Combine fixtures still passed. On that same disposable test disk, unchanged Ghostty moved past the missing CoreTransferable image and stopped at missing **SwiftUI**, exit 134 before any window. The new error does not confirm the three missing CoreTransferable bindings or Apple protocol layouts. The two packaged Mach-O files reproduced byte-for-byte on cross-build. No physical Acer experiment or production install occurred.
