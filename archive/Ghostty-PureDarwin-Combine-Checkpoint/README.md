# Ghostty compatibility checkpoint: native Combine + Swift AppIntents

Work target: unmodified Ghostty 1.4.0 for Intel, tested on a disposable PureDarwin 26.5 (25F74) VM. This is not a Ghostty release, a new operating system image, or a general Apple framework replacement. Do not install development frameworks onto a normal system.

- **Combine:** MIT-licensed OpenCombine 0.14.0 rebuilt as a real Swift module named `Combine`, with a PureDarwin pthread adapter. Source changes add functional `CombineLatest` and `MergeMany`. The compiler emits normal Swift metadata and exports, not aliases. The original Intel Ghostty executable has 92 strong Combine bindings; all 92 names are present in the candidate’s Mach-O export trie. A symbol-name match is not a promise of Apple-equivalent type layout, semantics, or scheduler/backpressure behavior in all cases. In particular, the pipeline-based latest operator uses OpenCombine’s merge/scan behavior and is not claimed identical for every demand edge case.
- **AppIntents:** the previous 164/191 result is now 167/191 in the export-name audit. The increment adds real enum resolution and the exact constant keyboard/input options initializer. The fixture verifies valid and invalid enum values plus rejected unactivated resolution. **24 import names remain unmatched.** The remaining work includes API signatures that use Apple's Swift Foundation types and compiler-level constraint/metadata differences. This is not a complete AppIntents binary ABI.
- **Other launch gaps:** stock PureDarwin still lacks CoreTransferable, SwiftUI and other direct Swift overlay libraries Ghostty asks for, even with these two candidates. Static audit also found independent Swift Foundation and Swift UniformTypeIdentifiers bindings absent from stock guest exports. The final guest log records the first failure the loader actually reported; it does not imply later imports have been validated.

## Rebuild

In `Combine`, unpack `opencombine-0.14.0.tar.gz` to restore `OpenCombine-0.14.0/`. The observed SHA-256 of the [official project release source](https://github.com/OpenCombine/OpenCombine/releases/tag/0.14.0) is `a5384b3f26e37099011b836e042e706412c56c39811d5a21bd0fa6855a8f718c`. The package includes the upstream license. Then run `build-darwin.sh` with `SWIFTC` (Swift 6.0.3 host toolchain), `CLANG` and `LD64` (Mach-O capable), `PD_SDKROOT` (PureDarwin SDK), `PD_SWIFT_LIBDIR` (stock guest Swift dylibs), and `SWIFT_DARWIN_RESOURCES` (matching Swift toolchain's macOS resources).

In `AppIntents`, the equivalent `build-darwin.sh` uses `PD_SWIFT_CORE` and `PD_SWIFT_CONCURRENCY` pointing at the two individual stock guest dylibs. No guest or Apple runtime binaries are bundled. `abi-gate.py` compares the original executable against a provider’s Mach-O export trie. Files in `VM-only` were built for an isolated test disk; they are not an installer.

Diagnostic evidence and the rechecked import lists are in `Evidence`.

## Measured guest result

The native Combine consumer passed observable object and published-property updates, cancellation, CombineLatest/MergeMany composition, and AsyncPublisher iteration. Both AppIntents consumers also exited 0, including tested enum resolution. The unchanged original Ghostty no longer reported a missing Combine image on this test disk. Its actual first fatal missing library was **CoreTransferable**, then it exited 134 without showing a window. Source-port fixture behavior was verified; full binary compatibility and physical Acer performance were not.
