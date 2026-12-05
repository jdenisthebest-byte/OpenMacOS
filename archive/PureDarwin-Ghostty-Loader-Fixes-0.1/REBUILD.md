# PureDarwin Ghostty loader compatibility patches (Intel x86-64)

VM-only checkpoint for the PureDarwin 26.5 (25F74) lab. These are targeted Swift
runtime overlays, not a system-wide install and not a replacement for Apple's
runtime. Never replace Apple system components with these binaries. Original
Ghostty is not bundled or modified. The packaged Swift modules are intended as
implementation inputs for the project's build; compatibility with anything
outside the lab is unverified.

## Overlays
- **System**: genuine Swift System 1.6.4 FilePath source subset and POSIX glue.
- **UniformTypeIdentifiers**: typed Swift layer over the existing PureDarwin
  Objective-C framework, including identifier, MIME, extension and conformance
  lookups. Exported declarations are process-local. The original
  Foundation.URLResourceValues.contentType extension is not provided.
- **_StringProcessing**: upstream Swift 6.0.3 regex engine, parser, and Unicode
  data C sources; parser is linked into the tested overlay.
- **AppKit**: Swift entry points delegating to stock PureDarwin NSApplicationMain
  and NSBeep.
- **os**: typed logger backed by PureDarwin's native os_log_create and
  os_log_with_args. Host operating-system log level, privacy and formatting
  apply; image-level attribution is supplied by caller, not call-site tracing.
- **CoreGraphics**: Core Graphics color and drawing entry points plus value
  conformances. Tiled drawing uses a bounded repeat path, and is not a
  performance-equivalent GPU implementation.

Build with Swift 6.0.3 cross resources and LLVM 19. Supply SWIFTC, CLANG, LD64,
PD_SDKROOT, PD_SWIFT_LIBDIR, and SWIFT_DARWIN_RESOURCES. Extract each vendored
source tarball in its respective overlay directory. Set PD_GUEST_UTTYPE_FRAMEWORK
to the matching PureDarwin Objective-C UniformTypeIdentifiers Mach-O file. These
builds are based on stock PureDarwin userland and do not ship any guest libraries
or SDK files. Each module's build-darwin.sh creates the library and its standalone
fixture. Tests/stage*.cmd document the existing lab paths, not a standalone
installation.

Upstream archives and original licenses:
- https://github.com/apple/swift-system/tree/1.6.4
  SHA-256: 890c529672754df3c056b3d0d7d5ce7b2ea3e872c61b16b14cfd5346b83cba39
- https://github.com/swiftlang/swift-experimental-string-processing/tree/swift-6.0.3-RELEASE
  SHA-256: 6c34cfdf934eb781169866a66505e11541861ba638b05fd4ed87f8c34a6fa55e

## Reading the evidence
Numbered VM transcripts show actual loader progression. Per-overlay name audits
compare Intel import names to Mach-O exports. They do not prove Apple ABI
compatibility. Some symbol table reports also list a Swift autolink marker
that isn't referenced by the original executable's chained bind table.
See RESULT.md for the final observed launch and fixture statuses.
