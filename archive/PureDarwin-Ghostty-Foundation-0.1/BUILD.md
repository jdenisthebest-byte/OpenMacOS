# PureDarwin Ghostty Foundation and WebKit checkpoints

This is an experimental x86-64 PureDarwin 26.5 laboratory build. It is not
a drop-in Foundation replacement for macOS or other installed systems.
The original app and stock guest binaries are not included. This archive
also carries the earlier WebKit checkpoint ZIP, which is separate from
the Foundation module.

Foundation retains the stock Objective-C and Swift providers through the
re-exported original compatibility dylib. It adapts the open-source
Swift Foundation 6.0.3 Data storage with guest-specific C and Objective-C
bridges. Locale-aware duration formatting uses the guest ICU library.
The new public interfaces are an intentionally partial port, not a
guarantee of metadata and layout compatibility with all Apple binaries.

## Rebuild

Use LLVM 19 and Swift 6.0.3 with the matching PureDarwin sysroot, Swift Darwin
resources and guest Swift runtime libraries. Set CLANG, LD64, PD_SDKROOT,
PD_SWIFT_LIBDIR, SWIFTC and SWIFT_DARWIN_RESOURCES. Extract the Swift
Foundation source archive under upstream/ and supply the original PureDarwin
Foundation Versions/C/Foundation as upstream/GuestFoundation and stock
/usr/lib/swift/libswiftFoundation.dylib as upstream/GuestSwiftFoundation.
The build relocates the unsigned original C-version wrapper by changing
only its Mach-O install name. The bundled VM-only overlay requires that
generated libPDFoundationBase.dylib already in the lab image.

Build the expanded overlay with PD_DATA_PORT=1 and set PD_OUTPUT to
a build directory. The optional PD_FIXTURE setting selects the standalone
Swift test under Tests/. The test-stage commands are for the disposable
lab image with the earlier Swift, Security and WebKit checkpoints. They
are not an installer.
 
Upstream: [Swift Foundation 6.0.3](https://github.com/swiftlang/swift-foundation/tree/swift-6.0.3-RELEASE).
