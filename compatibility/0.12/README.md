# OpenMac OS 0.12 Chrome and Word tests

The 0.12 overlay adds the Intel framework entry points needed for Chrome and Word to get past their first missing libraries on the OpenMac 0.11 VM. The original applications were tested on Darwin 25.5.0 in a network-isolated x86_64 QEMU guest. [VM test output](evidence/launch-probes.txt)

| Application | OpenMac 0.11 | OpenMac 0.12 | Remaining workflow |
| --- | --- | --- | --- |
| Google Chrome for Testing 158.0.8127.107 | Loader stopped at CryptoTokenKit | Loader passes CryptoTokenKit and CoreMediaIO, then stops at CoreBluetooth | Browser version output, rendered page and JavaScript result |
| Microsoft Word 16.115.3, build 26112915 | Loader stopped at CallKit | Loader passes CallKit, then stops at Photos | Open, edit, save and reopen a local DOCX using an activated copy |

The native fixture passed checks for the token watcher, call observer and media device list. This VM has no smart-card provider, telephony provider or CoreMediaIO devices. The providers report those empty states and return errors for unsupported media queries.

## Run the VM tests

Use a staged OpenMac 0.11 VM and a Linux host with Python, e2fsprogs, QEMU and OVMF. Keep the vendor bundles and their internal symlinks intact. Use the x86_64 Chrome for Testing build and an Intel or universal copy of Microsoft Word. [OpenMac 0.11 build instructions](../0.11/) · [Google's Chrome for Testing downloads](https://googlechromelabs.github.io/chrome-for-testing/) · [Microsoft's Word for Mac downloads](https://learn.microsoft.com/en-gb/OfficeUpdates/update-history-office-for-mac)

From the repository root, create a fixture directory with these files.

| Input | Path inside `test-inputs/` |
| --- | --- |
| Chrome for Testing bundle | `apps/chrome/Google Chrome for Testing.app` |
| Word bundle | `apps/word/Microsoft Word.app` |
| `compatibility/0.11/browser-proof.html` | `browser-proof.html` |
| `run-unprivileged` from the 0.11 kit fixtures | `run-unprivileged` |
| `word-proof.rtf` from the 0.11 kit fixtures | `word-proof.rtf` |
| `compatibility/0.12/fixtures/providers-fixture` | `providers-fixture` |

```sh
python3 compatibility/0.11/stage-vm.py openmac-0.11.img chrome-word-lab \
    --runtime compatibility/0.12/overlay --fixtures test-inputs
bash compatibility/0.11/run-vm.sh / chrome-word-lab
```

The runner uses a disposable Chrome profile and launches Chrome under the guest's `nobody` account with its normal sandbox flags. A headless DOM test passes only when Chrome prints the fixture's script-generated result `42`. Word receives a local RTF for a launch check. The serial log can establish loader progress. Document editing and activation require separate interactive checks.

## Rebuild the overlay

Use Clang and ld64.lld 19 with the PureDarwin SDK extracted from the 0.11 image. Use the SDK's public headers and its `libSystem`, `libobjc` and Foundation libraries, including their reexports.

```sh
bash compatibility/0.12/build-providers.sh clang-19 ld64.lld-19 "$PUREDARWIN_SDK" \
    compatibility/0.9/Source/Sources/availability-compat.h provider-build
```

The output directory contains the Mach-O providers, their SHA-256 overlay manifest and the executable provider fixture. The build and test procedure preserves the original application bundles.
