# Ghostty compatibility checkpoint 0.4

**Not a working Ghostty release.** The unchanged Intel Ghostty 1.4.0
executable still stops in the loader, before opening a GUI or terminal.
No screenshot is included. The archive is a delta for the existing
PureDarwin 26.5 (25F74) Intel VM project and the 0.3 compatibility build.
It must not be installed on stock macOS or a working system. No Microsoft
or Reef application work is included.

## Verified functionality

- App Intents: all 191 direct Intel import names match. The test runs
  localized entity fields, optional/required defaults and the stepper,
  numeric range boundaries, enum choices, dynamic entity options, an
  actual folder type and in-process intent dispatch. Local authentication
  stays unavailable and fail-closed. The app passed the App Intents
  name-resolution phase; this is not proof of all Apple Swift ABI behavior.
- AppKit: scroll notifications surround movement of an actual AppKit clip
  view. Native window selection, membership ordering, detach and close
  passed. The window group has no visual tab strip or overview.
- CoreTransferable: all ten direct Intel import names match. An asynchronous
  in-process native item provider passes a typed Unicode transfer and
  rejects missing and oversized representations. No file access grants,
  cross-app clipboard service, or full transfer format support.
- The accessibility query denies authorization rather than granting
  global keyboard monitoring. The Dock fixture toggles and restores
  the saved InstaDock setting; no live Dock UI change is claimed.
- CoreFoundation URL key compatibility does not supply a content
  classifier. Requests that require an unknown content classification
  still fail closed.

## Lab layout

Source directories are overlays for the corresponding folders in the lab
workspace. The scripts expect its matching PureDarwin SDK, Swift 6.0.3
compiler/Darwin resources, LLVM 19, Foundation, Combine and Swift UTI
components, and original unsigned stock VM dylibs. The supplied tests are
not a standalone image and don't include the unchanged Ghostty bundle.

The standalone runtime binaries replace the 0.3 AppIntents, Foundation
and CoreTransferable runtime binaries at the same path. The new helpers
are installed at `/usr/lib/libPDAppKitScroll.dylib`, `/usr/lib/pdAX`,
and `/pd/ur` only in a powered-off, disposable PureDarwin guest. Apply each
source patcher's additive re-export to the stock library named in its
README. Stock and patched stock OS libraries are not redistributed, and
each patcher rejects the wrong input. In the existing lab harness stage
only after QEMU is off; keep the previous unmodified image for rollback.

The files in Evidence show the first failed loader lookup, not all
failures. Comparing export names is a static audit, not application
behavior. Release verification still requires an actual Ghostty terminal
window, accepting input and showing command output.

The CoreGraphics fixture also passed: it constructed a color in the
native named Gamma 2.2 grayscale space and verified its components.
That checkpoint's helper installs at `/usr/lib/libPDGray.dylib` using the
same stock-verified patch approach. The original app's next missing
entry is `CGContextSetAllowsFontSmoothing` in CoreGraphics. The existing
`CGContextSetShouldSmoothFonts` is a rendering preference, not the
separate "allows" policy, so the checkpoint does not alias the two.
