# VM test scope

The VM boots an Intel PureDarwin 26.5 / 25F74 guest with QEMU/OVMF, 4 GiB of RAM, and no network. The original Intel Ghostty 1.4.0 executable is byte-for-byte unchanged and its SHA-256 is recorded beside the logs.

A fixture checks the declared subset, not Apple ABI parity: native window focus and text entry; scoped environment and preference reduction; observable subscriptions and two-way binding; mounting AppKit views; layout geometry and insets; native scroll offsets; multiline and Unicode editor changes. The Flutter/Windows/Android projects were not changed. No hardware or USB device was written.

In the packaged 0.7 build, 219 of 654 direct strong imports from SwiftUI
matched export names. This is an exact-name audit, not a percentage of
feature support. The unchanged Ghostty executable progressed beyond
`ScrollView` and `TextEditor`, then stopped at `_ShapeView` before it reached a
terminal window.

A freshly reconstructed 0.7 image cold-booted to the PureDarwin desktop
under fresh UEFI state. The menu, dock, and the operating system's
Terminal app were visible. That Terminal is not Ghostty.
