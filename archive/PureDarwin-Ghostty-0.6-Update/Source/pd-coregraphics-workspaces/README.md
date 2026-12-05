# PureDarwin Argon workspace compatibility

This bridge uses the pinned PureDarwin WindowServer to check actual
per-process window IDs and their visibility. It maps the live Argon
desktop to one session identity derived from its real Wayland socket.
No additional virtual desktops, global window enumeration, or fullscreen
macOS Spaces are fabricated. Unknown sessions fail closed.

The correct public AppKit window ID is a positive 32-bit token. The
native backend holds that bit pattern in a signed C integer. Some
windows looked negative to macOS applications, which legitimately
interpret negative values as unavailable. The AppKit add-on converts
only verified live negative tokens to unsigned positive values. Cocoa
sentinels and unknown IDs are not remapped.

Blur requests enable or clear the existing effect region; they do not
configure macOS per-window blur strength and the tests do not prove a
blurred pixel. The original IDs, close/visibility handling, rejection
tests, and native requests were exercised in PureDarwin's VM.

For the matching in-tree bridge used by the test, see [PureDarwin WindowServer](https://github.com/PureDarwin/PureDarwin/blob/4edd63a20f65ca941233ee7cd4da01fe5e4f0953/src/Frameworks/WindowServer/rpc_wayland.c).
