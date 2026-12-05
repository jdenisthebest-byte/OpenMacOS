# PureDarwin Ghostty Foundation checkpoint

This is an experimental x86-64 PureDarwin 26.5 laboratory build. It does
not replace Foundation on macOS or an installed OS. Unchanged Ghostty and
guest OS binaries are not bundled. The separate release-notes WebKit
overlay remains a prerequisite, along with earlier checkpoint libraries.

The compatibility build retains the stock Objective-C and Swift Foundation
providers through the relocated original compatibility dylib and adds new
Swift APIs to the original Foundation framework install name. It adapts the
open-source Swift Foundation 6.0.3 Data storage and adds native bridge code.
The new public interfaces are an intentionally partial port, not a guarantee
of layout/metadata compatibility with all Apple applications.

Use LLVM 19 and Swift 6.0.3 with matching PureDarwin sysroot, Swift Darwin
resources and runtime dylibs. Set CLANG, LD64, PD_SDKROOT, PD_SWIFT_LIBDIR,
SWIFTC and SWIFT_DARWIN_RESOURCES. Extract the Swift Foundation archive
under upstream/ and supply the exact original PureDarwin Foundation
Versions/C/Foundation as upstream/GuestFoundation and stock
/usr/lib/swift/libswiftFoundation.dylib as upstream/GuestSwiftFoundation.
The build relocates the unsigned original C-version wrapper by adjusting
only its Mach-O install name. The bundled VM-only binary requires that
generated libPDFoundationBase.dylib. For the expanded build, use
PD_DATA_PORT=1 and optionally set PD_OUTPUT. Evidence lists the actual
runtime results, which are distinct from symbol-name matches.
