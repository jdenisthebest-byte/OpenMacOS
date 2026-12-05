# PDSwiftUI source compatibility prototype

This is an opt-in API for source ports. It is **not** Apple's SwiftUI, does not
install a system framework, does not satisfy `import SwiftUI`, and does not
make unmodified Ghostty, NetNewsWire, CotEditor, or IINA run. In the audited
Intel binary, Ghostty has 716 undefined imports associated with Apple SwiftUI,
including Swift metadata and protocol witness symbols. Those interfaces need
actual binary-compatible implementations; changing a library name is not a fix.

## Runnable on the PureDarwin test image

`build/pd-swiftui-fixture` is an x86-64 Mach-O executable linked directly
against the tested PureDarwin AppKit, Foundation, Objective-C runtime, and
libSystem. Run it in the Argon desktop session for a small window with a text
field, Update button, and an output label. No frameworks or system files
need changing. For a disposable guest:

```sh
./pd-swiftui-fixture --self-test
```

The self-test initializes the AppKit window, sets Unicode text and invokes the
text-edit callback, then calls AppKit's real button action and checks that the
label changed. It also verifies blank input does not submit and a second
valid value does update. Success is `PD_SWIFTUI_APPKIT_OK`. The test runs
programmatically, not with a physical keyboard or mouse, and is not proof of
GPU acceleration. The AppKit fixture was tested in the project test VM; see
the parent integration log for exact environment and result.

## Source API

The source-level Swift DSL in `swift/PDSwiftUI.swift` exposes nested vertical
and horizontal stack constructors with a result builder, static text, one
bound text field, one submit button, and one output label. This first renderer
deliberately binds one of each interactive control to a small C state model.
Neither a SwiftUI property wrapper like `@State` nor generic callbacks,
navigation, animation, layouts beyond the fixed stack renderer, nor Apple's
declarative API is implemented. Sample usage:

```swift
let view = PDView.vStack {
    PDView.text("Enter text")
    PDView.hStack {
        PDView.textField(initial: "")
        PDView.submitButton("Update")
    }
    PDView.submittedValue
}
_ = view.runWindow(titled: "A PureDarwin app")
```

For a real Swift port, include the Swift source (or build it as a module),
provide `src` as a C module import path and link the compiled C/Objective-C
renderer with PureDarwin's AppKit, Foundation and libobjc. The Swift caller
was compiled and run with Swift 6.0.3 on Linux against an assertions-only
renderer entry point to check the real Swift-to-C tree, Unicode, and input
validation; the Swift caller was not compiled for or run on PureDarwin.

## Rebuild and tests

- Host C test:
  `cc -std=c11 -Wall -Wextra -Werror src/PDViewModel.c tests/state-test.c -o /tmp/pd-state-test && /tmp/pd-state-test`
- Swift source/bridge test: `./test-swift-bridge.sh`, optionally with
  `SWIFTC` pointing to your Swift compiler.
- For the project toolchain, set `PD_TARGET_CC` to the Integration
  `pd-target-cc` script, and configure its Clang/LLD paths and PureDarwin
  sysroot. Then run `./cross-build.sh`.
- Native build on a compatible PureDarwin development install with the
  necessary compiler and headers: `./guest-build.sh` (cross-build validated;
  native build script provided for convenience).
