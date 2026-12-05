# PureDarwin SwiftUI checkpoint 0.1 (Intel x86-64)

This is an independent implementation compiled as a real Swift module with the
Mach-O install name `/System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI`.
It backs ordinary source-level `import SwiftUI` with native PureDarwin AppKit
controls. The checkpoint is not Apple SwiftUI and is **not** a drop-in replacement
for existing macOS binaries. Stage only in a disposable PureDarwin image. Never
replace the framework on macOS or an installed system.

## Included
- Typed `View` and `ViewBuilder` (including conditional, optional and multi-child
  content), `Text`, `Button`, `TextField`, `VStack`, `HStack`, `Group`, `AnyView`,
  `EmptyView`, `Spacer`, `ForEach` and basic padding.
- Root-level `@State`, derived `Binding` with writable key paths, and a main-actor
  `PDWindow` host that tracks state reads and refreshes real AppKit controls.
- A separately compiled fixture using only the module's public API and testing
  SPI. It verifies a visible window, AppKit button actions, Unicode edits,
  conditional/deduplicated rows, and state invalidation outside a button action.
- Exact original Intel Ghostty import audit and VM guest transcript.

Native controls are reconciled by position and kind. Unlike full SwiftUI this
does not carry nested `@State` across reconstructed views, preserve row-level
identity during reordering, implement field placeholders or focus bindings, or
provide the full SwiftUI layout, App/Scene lifecycle, accessibility, animation,
localization, menus, and platform-view protocols. There is no terminal rendering
layer. The fixture exercises AppKit controls programmatically, not physical
keyboard/mouse input or Acer GPU acceleration.

## Rebuild
Set `SWIFTC` to Swift 6.0.3, `LD64` and `CLANG` to LLVM 19 Mach-O linker and
Clang, `PD_SDKROOT` to the matching PureDarwin SDK/sysroot, and
`PD_SWIFT_LIBDIR` to the matching guest's Swift runtime library directory.
`SWIFT_DARWIN_RESOURCES` is the Darwin Swift 6.0.3 compiler resource directory.
Run `sh build-darwin.sh`. Set `PD_OUTPUT` to override the output path. Compiler
resources and guest system libraries are not included. This checkpoint is built
and tested for the PureDarwin 26.5 guest, not older macOS releases. The minimum
OS field in the Mach-O file is compiler input, not a compatibility claim.

Run the fixture after the compositor starts in a disposable guest. The
`Tests/stage.cmd` and `Tests/guest-check.sh` document the existing lab image's
paths and the sequence used to retest the previous frameworks and untouched app.
They are not installers. The existing lab image already has the prior
AppIntents, Combine and CoreTransferable checkpoint files; those are not bundled
here. Upstream Ghostty is not included.

## References
The public API shape was checked against Apple's
[ViewBuilder](https://developer.apple.com/documentation/swiftui/viewbuilder),
[State](https://developer.apple.com/documentation/swiftui/state),
[Binding](https://developer.apple.com/documentation/swiftui/binding), and
[AppKit hosting](https://developer.apple.com/documentation/swiftui/nshostingview)
documentation. No system framework code was copied.
