# PureDarwin local intents developer preview

`PDAppIntents` is a small native library for source ports. It performs typed actions inside the app that registered them. It is **not** Apple's Swift AppIntents ABI. No stock Ghostty executable, Apple Shortcuts, Siri, app entity discovery, widget system, or background intent broker is supplied by it.

An application creates a read-only table of allowed action IDs and their parameter schemas, and registers its own concrete handlers. The app's trusted foreground UI supplies an explicit user-activation flag. The library validates required parameters, types, bounds, duplicate or unknown arguments, and cancellation before invoking any handler. It does not allocate memory, download anything, execute programs, or run a user's input as a command. Any threading and UI dispatch come from the caller. The fixture uses the same dispatcher an app would link, with three handlers operating on a fixture terminal model (focus, read details, show palette); it does not manipulate a Ghostty window.

## Build and test

- Host/native reference: `make test`. The supplied test validates real state changes as well as denied foreground/activation, cancellation before entry and after validation, and invalid arguments that do not touch state. GCC strict and UBSan baseline runs passed.
- Swift source interop: `make test-swift SWIFTC=/path/to/swiftc` imports the public module map, registers a Swift handler in the C library, proves denied activation leaves state unchanged, and proves authorized dispatch changes the Swift-owned state. Swift 6.0.3 on x86-64 Linux passed with `PD_APPINTENTS_SWIFT_INTEROP_PASS`. No Swift compiler/interop run was performed inside PureDarwin. This is source interop, not emulation of Swift AppIntents metadata or witnesses.
- For a pinned PureDarwin-compatible cross compiler and sysroot: `PD_TARGET_CC=/absolute/path/to/pd-target-cc ./build-darwin.sh`. Use the integration tool's required compiler, Mach-O linker and sysroot environment variables. It produces Intel Mach-O executables and a dynamic library.
- Start `local_intents_dynamic_probe` in a test guest with `libPDAppIntents.dylib` adjacent. The executable links that dylib by `@loader_path`. The fixture reports `PD_APPINTENTS_REJECTION_OK`, `PD_APPINTENTS_STATE_OK`, and `PD_APPINTENTS_FIXTURE_PASS` before exiting 0. The dynamic C probe emitted all three markers and exited 0 in the tested PureDarwin VM. The static fixture is `local_intents_probe`.

## Original Ghostty boundary

`abi/ghostty-1.4.0-intel-appintents.json` records the 191 unique AppIntents undefined symbols in the official Ghostty 1.4.0 Intel executable, using its two-level Mach-O library ordinals. This is distinct from a runtime registration/call trace. The symbols include Swift type metadata, protocols, conformance descriptors, and witnesses, rather than a simple C API. This library deliberately uses different symbols and does not install at Apple's AppIntents path. A source port can use registered frontend actions without Apple Shortcuts but must be rebuilt and tested. An unchanged vendor binary still needs the actual missing Swift ABI and other framework dependencies from the compatibility report.

Reproduce the static inventory: `python3 abi/audit_ghostty.py Ghostty.app/Contents/MacOS/ghostty`.

Upstream references: [Focus Terminal action](https://github.com/ghostty-org/ghostty/blob/v1.4.0/macos/Sources/Features/App%20Intents/FocusTerminalIntent.swift), [Command Palette action](https://github.com/ghostty-org/ghostty/blob/v1.4.0/macos/Sources/Features/App%20Intents/CommandPaletteIntent.swift). These are behavior references, not imported source files.

The vendor app also ships a separate registration payload: the pinned bundle's `Metadata.appintents` declares 12 actions, two entities, and two queries. See `abi/ghostty-1.4.0-registration-summary.json`. The library cannot publish that metadata because it does not implement Apple's discovery protocol. Of the 191 undefined symbol-table entries, 165 are strong references and 26 are weak references.
