# Verified result

PureDarwin 26.5 (25F74), QEMU/OVMF x86-64, offline, software compositor.
Both fresh cross-build outputs matched the staged binaries byte-for-byte.
The original guest Ghostty executable matched the publisher image extraction
(SHA-256: 4b30ac9b049cdf9eb75b6d8c7764856c2b882de97c688dce8a1b80916b55271b).

- Native SwiftUI fixture exited 0 after opening an AppKit window and checking
  Unicode editing, native button callbacks, observed state, conditional
  content, and collection rendering.
- Previous AppIntents, Combine and CoreTransferable fixtures all exited 0.
- Unmodified Ghostty 1.4.0 Intel stopped at missing
  `/usr/lib/swift/libswiftSystem.dylib` rather than at the missing SwiftUI image.
  Exit 134; no terminal window. This means the dependency scanner saw the
  SwiftUI image. It does not mean Ghostty's SwiftUI imports successfully bound.
- Of 716 unique direct SwiftUI chained imports, 55 strong names are present.
  599 strong and 62 weak names have no export in this checkpoint.
  A matching export name is not proof of Apple type layout, witness-table
  compatibility, or semantics.
- The original OS image and the physical Acer were not modified.
