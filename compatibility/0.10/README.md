# OpenMac app compatibility VM kit

OpenMac 0.10 updates the PureDarwin 0.9 compatibility image. It targets Intel macOS executables and the Intel slices of universal app bundles. The test guest uses Darwin 25.5.0 on QEMU with an AMD EPYC-Rome CPU model and guest networking disabled.

[Results for all 62 requested targets](RESULTS.md)

## Apply the runtime update

Use Linux with Python 3.11 or later, zstd, e2fsprogs, QEMU and OVMF. Allow about 10 GiB for the image files and temporary staging. A large collection of app bundles requires additional space. The stage script writes a new image and validates the original library hashes and installed bytes.

If you downloaded the ready VM image, decompress it with `zstd -d --sparse OpenMac-0.10-VM.img.zst -o openmac-0.10.img` and use the last command below. To apply the update yourself, download the 0.5 base and the 0.9 update. Extract the 0.9 ZIP, then run the commands from this kit's directory. Adjust the OVMF paths for your installation.

`0.5 base image` · `0.9 runtime update`

```sh
zstd -d --sparse PureDarwin-Compat-Boot-0.5.img.zst -o openmac-0.5.img
python3 PureDarwin-App-Compatibility-0.9-Update/apply-update.py openmac-0.5.img openmac-0.9.img
python3 stage-vm.py openmac-0.9.img openmac-0.10.img --runtime overlay
bash PureDarwin-App-Compatibility-0.9-Update/boot-qemu.sh openmac-0.10.img /usr/share/OVMF/OVMF_CODE_4M.fd /usr/share/OVMF/OVMF_VARS_4M.fd
```

## Reproduce a test

Create a directory with the copy of the vendor app bundle you want to test. Keep each bundle's internal symlinks and metadata. Copy `browser-proof.html` and the two files in `fixtures` into the root of that directory. The guest records each test and its exit code in `serial.log`.

| Item | Path inside the fixture directory |
| --- | --- |
| Firefox 161.0 | `apps/firefox/Firefox.app` |
| Chromium Intel | `apps/chromium/Chromium.app` |
| Standalone Intel CLI | `cli/<id from targets.json>` |
| Go for Darwin amd64 | `cli/go-toolchain/bin/go` |
| Homebrew release tree | `cli/brew/bin/brew` |
| Additional GUI app | Add a line to `gui-programs.tsv` with the target ID, then a tab, then the executable's path relative to the fixture directory |

Use `/` as the QEMU root on a Debian host with the standard packages installed. The runner also accepts a directory containing an extracted Debian QEMU and OVMF installation.

```sh
python3 stage-vm.py openmac-0.9.img openmac-test --fixtures test-inputs --runtime overlay
bash run-vm.sh / openmac-test
```

## Runtime sources

The build recipes use Clang and LLD 19, the PureDarwin SDK headers and Mach-O libraries from the 0.9 image, and the reexport tool from the 0.9 source archive. The network utilities use `network_cmds-741.100.2` and the corresponding PureDarwin port and libc networking functions. The test logs cover the new runtime directly. The Ghostty result comes from a separate run with the experimental SwiftUI checkpoint installed.

The `ifconfig` port supports the network link conditioner model exposed by this kernel. The routing checks use the VM's loopback interface.

[PureDarwin source](https://github.com/PureDarwin/PureDarwin/tree/49d75f3d63deb36e03f02fe5d6a63bf03fdad3d7) · [network_cmds source](https://github.com/apple-oss-distributions/network_cmds/tree/network_cmds-741.100.2)
