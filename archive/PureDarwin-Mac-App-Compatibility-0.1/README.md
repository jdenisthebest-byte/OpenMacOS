# PureDarwin Mac App Compatibility Checkpoint 0.1

This patch adds `pd-app doctor` to the existing Acer PureDarwin project. It reads the Intel Mach-O executable in an unchanged Mac app and checks its direct load commands against the PureDarwin filesystem without executing the app. It does not install or replace any framework, change app signatures, or make either tested app launch.

## Results

Board and build target: Acer Aspire A315-24P / Ryzen x86-64. Examined the published **PureDarwin Acer Sloth preview**, compressed SHA-256 `b4f9d5ebb5ad40583e31a90aebe6e79e37a521fc776192aac0b7d298388f9054`. No physical Acer test.

| Original Mac build | Intel slice | Direct non-weak file gaps in the preview | Notable missing files |
| --- | --- | ---: | --- |
| [Ghostty 1.4.0](https://ghostty.org/download), build 18457 | x86-64 (universal bundle) | 10 | AppIntents, Combine, CoreTransferable, SwiftUI, six Swift libraries |
| [NetNewsWire 7.2.1](https://github.com/Ranchero-Software/NetNewsWire/releases/tag/mac-7.2.1) | x86-64 | 6 | CloudKit, CoreSpotlight, SwiftUI, three Swift libraries |

Verified package digests: Ghostty DMG `3a02075dbd24318d778426af41dee5507d53ecc4578ede96912ec9ce6d18d3e8` (computed after official download); NetNewsWire ZIP `9459896e516ac6c34685b38111dc456a3d1a4e49c964e40bc8f8af8fdc3b17db` (matched publisher). The executable paths, framework names, results and weak dependencies are in `results/*.json`. PureDarwin has files at the Metal and MetalKit paths used by Ghostty; this does not prove their imported symbols, shader rendering or GPU acceleration.

Static file presence does not prove correct symbols, framework ABI, dependent libraries, GPU rendering, cloud services, or any app launch. The checker does not parse dyld shared caches. For app-bundled libraries it checks only direct references from the main executable, including its rpaths.

## Actual launch test

In an offline QEMU 10.0.13 guest with OVMF, an EPYC-Rome TCG CPU profile and 4 GiB RAM, PureDarwin 26.5 build 25F74 reached the Argon desktop. The original bundles were staged on a disposable copy of the disk. Both passed the existing `pd-app check`; both aborted with status 134 through `pd-app run` before opening a window. Ghostty's first fatal loader error was missing **AppIntents**. NetNewsWire's was missing **CloudKit**. Both also logged that the dyld shared cache could not be opened on the preview. See `results/PureDarwin-VM-app-launch.log` for the exact guest output.

A targeted static check of x86-64 undefined-symbol tables found 191 AppIntents and 716 SwiftUI imports in Ghostty's main executable. In NetNewsWire, the main executable names one CloudKit symbol while the bundled Account framework names 22 more CloudKit symbols. These counts are from the symbol tables, not measurements of calls that executed. See `results/selected-undefined-imports.json`.

## Apply and use

The patch is based on PureDarwin `4edd63a20f65ca941233ee7cd4da01fe5e4f0953` **after** applying the previously delivered `PureDarwin-Acer.patch`. In that source checkout:

```sh
git apply --check /path/to/PureDarwin-app-doctor.patch
git apply /path/to/PureDarwin-app-doctor.patch
```

The patch wires the tool into both the Acer Nix image and the Acer preview overlay builder. Once installed in PureDarwin, run:

```sh
pd-app doctor "/path/to/Ghostty.app"
pd-app doctor "/path/to/NetNewsWire.app" --json
```

The standalone copy can also run on a host against a mounted guest root using `--root /path/to/guest-root`. To inspect the extracted root partition without mounting it, generate the inventory first:

```sh
7zz l -slt root.ext4 | python3 tools/acer/7zip-ext-inventory.py > root.json
python3 tools/acer/pd-app-doctor "/path/to/Ghostty.app" --inventory root.json
python3 -m unittest discover -s tests -v
```

Exit 0 means the direct non-weak dependency paths were found, 2 means they were not all found, and 1 means the requested bundle or data is invalid or unreadable. A zero exit status is not a launch result.

## What to implement next

1. Use the real launch trace to select the first missing library. Compare the exact x86-64 imported symbols and Swift ABI before adding any compatibility implementation. A library that merely has the right filename is not a fix.
2. Prove SwiftUI with a visible window whose text field and button both work through Argon. Ghostty additionally needs the other required frameworks and a rendering path. Its success test is an unchanged window that echoes typed input, opens a tab, and redraws on resize.
3. Prove NetNewsWire separately with an On My Mac account and a local RSS feed: mark an item read or starred, quit, reopen, and confirm it persists. The app's CloudKit load dependency and actual iCloud sync are separate gates.
