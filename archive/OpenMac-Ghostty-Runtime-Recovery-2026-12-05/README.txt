OpenMac / PureDarwin Intel Ghostty compatibility recovery (December 5, 2026)
Development checkpoint, not a Ghostty terminal release or a bootable OS.
The unchanged Ghostty 1.4.0 Mach-O SHA-256:
4b30ac9b049cdf9eb75b6d8c7764856c2b882de97c688dce8a1b80916b55271b

The 03 guest passed Dispatch queue scheduling and work items, local-only scripting,
URL content-type classification, and the SwiftUI state/popover metadata fixture.
The original app got past the loader and entered the native NIB repair. No screenshot
of a real Ghostty terminal or proof of a shell command was obtained in this build.
Static direct-provider audit matched 2,619/2,619 strong import names including 654
from SwiftUI. This count does not measure behavior, Swift layouts or weak imports.
We include the 04 SwiftUI/value and KVO candidate separately; it is not the 03 proof.

Restore this source tree over the matching ghostty-recovery workspace with the
separate PureDarwin base/0.9 and 486 checkpoint assets. No untouched Guest OS image,
Apple SDK, original Ghostty app, relocated base dylib, or user data is included.
Use toolchain.env with the matching Darwin headers and Swift 6.0.3 cross compiler.
Regenerate the pinned link wrappers with their build.sh scripts. The already
installed legacy providers are identified and hash-checked by these scripts.
Keep retest.ext4 intact: stage-effects.sh creates a new disposable copy for every
label. The notes and logs distinguish the name audit, behavior fixtures, and actual
original app launch. The local scripting subset does not handle Apple events.
