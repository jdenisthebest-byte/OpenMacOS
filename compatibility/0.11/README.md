# OpenMac 0.11 compatibility checkpoint

This update targets Intel macOS applications on the OpenMac 0.10 PureDarwin image. The tests use original vendor executables in a network-isolated x86_64 QEMU guest. The VM uses a software renderer. The Acer laptop, hardware acceleration, and live account login still need their own tests.

## Apply the runtime

Install Python 3.11 or newer, e2fsprogs, zstd, QEMU and OVMF on the Linux host. Download the verified OpenMac 0.10 base and extract this kit. The staging utility verifies the provider checksums and creates a new disk image. Allow space for the base, the new image and a temporary root partition.

`OpenMac 0.10 base image`

```sh
zstd -d --sparse OpenMac-0.10-VM.img.zst -o openmac-0.10.img
sha256sum openmac-0.10.img
python3 stage-vm.py openmac-0.10.img openmac-0.11.img --runtime overlay
bash boot-qemu.sh openmac-0.11.img /usr/share/OVMF/OVMF_CODE_4M.fd /usr/share/OVMF/OVMF_VARS_4M.fd
```

The base SHA-256 is `0113e820a8ecbd4e9cf10068f6e3f3258c62dd248f800811f636332ac12f8b70`. Adjust the OVMF paths for the host. The launcher uses disposable writes and boots the desktop without the test fixtures.

## What changed

- AppKit gains per-window tab metadata, menu item identifiers, shortcut preference lookup and control writing direction. Foundation gains the home-directory URL and zeroing weak-map behavior used during Ghostty startup.
- The SwiftUI overlay fixes the x86_64 register return for `EdgeInsets(_all:)`. The same-account terminal helper implements the `login -flp` invocation that Ghostty uses for its shell. It runs with ordinary file permissions and validates the account and terminal before executing the command.
- PDFKit reads and renders pages through CoreGraphics. Quartz reexports those APIs. AVFAudio exposes the existing text and rate APIs through the framework path used by Word and Chromium.
- OpenDirectory reads local user records. The sandbox library compiles its supported file policies and hands them to the kernel for enforcement. Other policy constructs are rejected with an error. Chromium still requires more platform frameworks and its own complete sandbox policy.

## Reproduce the tests

Create a fixture directory and copy in `browser-proof.html`, the relevant files from `fixtures/`, and the vendor executables you want to check. The app bundles keep their original structure and internal symlinks. Leave entries absent to omit individual apps.

| Input | Fixture path |
| --- | --- |
| Ghostty 1.4.0 | `apps/ghostty/Ghostty.app` |
| Microsoft Word 16.114 | `apps/word/Microsoft Word.app` |
| Firefox 161.0 | `apps/firefox/Firefox.app` |
| Chromium 161.0.8202.0 snapshot 1763514 | `apps/chromium/Chromium.app` |
| Claude Code 2.1.330 for Intel macOS | `claude` |
| Bun 1.4.5 for Intel macOS | `bun` |

```sh
python3 stage-vm.py openmac-0.10.img openmac-test --runtime overlay --fixtures test-inputs
bash run-vm.sh / openmac-test
```

The runner also accepts the path to an extracted Debian QEMU and OVMF installation in place of `/`. The guest emits test outcomes to `serial.log`. The Claude test starts a loopback API fixture, invokes the real `Read` tool on a generated file, and verifies the returned content. The Firefox log prints the loopback address after `OPENMAC_BROWSER_FIXTURE`. The recorded Firefox screenshot comes from entering that address in the guest browser. Both tests keep the VM offline.

## Source and build inputs

`ghostty/build.sh` builds the original-runtime startup additions. `build-additions.sh` builds the remaining shared libraries, the login command and the regression fixtures. `ghostty/assemble.py` assembles the existing recovery checkpoint against the 0.10 base. `extend-runtime.py` adds the new layers and verifies the SwiftUI binary before applying the EdgeInsets correction. The source patch in `ghostty/SwiftUI-EdgeInsets.patch` applies the equivalent type change for a full SwiftUI rebuild.

`ghostty/SwiftUI-TransitionTrait.patch` is a source change for the next SwiftUI build. It adds the conformance that the default Ghostty title bar requests. The supplied payload contains the verified EdgeInsets change. The new conformance still needs a rebuild and a guest test with the matching Swift toolchain.

The build uses LLVM 19, the headers and providers from the PureDarwin guest SDK, the 0.9 Mach-O tooling, and PureDarwin revision `49d75f3d63deb36e03f02fe5d6a63bf03fdad3d7`. The SDK needs the CoreGraphics, AppKit and AVFoundation providers and their transitive reexports alongside the libraries under `usr/lib`. The pinned recovery checkpoint contains the SwiftUI source and its compiled recovery build.

[PureDarwin source](https://github.com/PureDarwin/PureDarwin/tree/49d75f3d63deb36e03f02fe5d6a63bf03fdad3d7) · `Ghostty recovery checkpoint` · `OpenMac 0.9 source tools`
