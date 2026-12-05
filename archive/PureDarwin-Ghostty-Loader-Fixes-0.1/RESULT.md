# Verified in PureDarwin 26.5 Intel VM

The original Ghostty 1.4.0 executable now passes the loader's missing-library
stage for the six listed Swift overlays. Standalone fixtures for all six exited
0: FilePath normalization/Unicode/raw bytes, file types, regex literals and
Unicode regex, native AppKit launch callback and beep, logging calls, and
graphics geometry and transparent color. The logging fixture verified calls
returned, not delivery to a system logging service. The graphics fixture did not
verify tiled pixels or geometry round-trips.

The next failure is an unresolved symbol in Sparkle, Ghostty's updater:

    dyld: Symbol not found: _kSecDigestSHA1
    Referenced from: .../Sparkle.framework/Versions/B/Sparkle
    Expected in: /System/Library/Frameworks/Security.framework/Versions/A/Security

Ghostty exits 134 before any terminal window appears. An export-name check
identified ten Sparkle Security imports absent from this guest Security image,
including digest and signature-verification transforms. No updater verification
or code signing behavior was bypassed. Remaining SwiftUI, AppIntents,
CoreTransferable, and Foundation compatibility gaps still apply. These changes
were made only to an offline disposable PureDarwin VM image; the physical Acer
and original OS image were untouched.
