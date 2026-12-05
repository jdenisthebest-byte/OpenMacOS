# Source and toolchain

The runtime additions target x86_64 Darwin. Use the SDK headers and libraries from PureDarwin commit `49d75f3d63deb36e03f02fe5d6a63bf03fdad3d7`, with the 0.5 boot image as the binary baseline. The update applies hash-checked Mach-O reexports and install-name changes. The original libraries are recovered from the base image during installation.

The native components were built with Zig 0.15.2 and LLVM's Mach-O linker from version 19. The Swift components use Swift 6.0.3 and matching Darwin resource files. SwiftUI additionally uses the ported Foundation, OpenCombine and CoreGraphics build inputs from the earlier compatibility work. Set the paths listed at the top of each build script. The shortcuts for individual components assume a staged PureDarwin SDK and the earlier Swift build directories. The supplied binaries can be installed using the updater without the compiler toolchain.

| Dependency | Source |
| --- | --- |
| PureDarwin | https://github.com/PureDarwin/PureDarwin/tree/49d75f3d63deb36e03f02fe5d6a63bf03fdad3d7 |
| Swift Crypto | https://github.com/apple/swift-crypto/tree/e8d6eba1fef23ae5b359c46b03f7d94be2f41fed |
| XAR | https://github.com/apple-oss-distributions/xar/tree/3efbc308e3699a4ab8258fd769f5853bae91a2dc |
| libxml2 | https://gitlab.gnome.org/GNOME/libxml2/-/tree/c94eb0210183b9d7cb43f8e7fddc6be55843ef49 |
| QuickJS | https://github.com/bellard/quickjs/tree/1febd3c32a91a246a452428b33020a4a5ebc2c21 |
| bzip2 | https://sourceware.org/pub/bzip2/bzip2-1.0.8.tar.gz |

The `Tests` directory includes native fixtures and a serial launch probe for the disposable guest. The probe records a visible window independently from process survival. A controlled termination after the timeout has exit status 143.
