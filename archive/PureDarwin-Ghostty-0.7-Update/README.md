# PureDarwin Ghostty runtime update 0.7

This is a small add-on for the exact **PureDarwin-Compat-0.6.img** raw image, not a replacement disk. It does not include Ghostty or Apple SDK binaries.

On a Linux test host with Python 3.11+, e2fsprogs, QEMU and OVMF, run:

```sh
python3 apply-update.py PureDarwin-Compat-0.6.img PureDarwin-Compat-0.7.img
bash boot-qemu.sh PureDarwin-Compat-0.7.img /path/to/OVMF_CODE_4M.fd /path/to/OVMF_VARS_4M.fd
```

The input image is checked by SHA-256 and never modified. The updater
writes a new regular image, validates each modified file and refuses to
overwrite anything. Allow at least 5 GiB free space in addition to the
input. The VM keeps its writes in a snapshot and has networking disabled.
Nothing in these commands writes to a USB stick or a host drive.

SwiftUI controls, geometry and native AppKit bridges are compatibility
subsets implemented for PureDarwin, not a drop-in Apple SwiftUI runtime.
Evidence includes serial VM test logs, the exact original-app import audit,
and updater tests. Export-name matches alone do not prove binary or
behavioral compatibility.

Ghostty 1.4.0 (Intel, unchanged) was tested separately in the diagnostic
guest. See the logs for its exact last loader error. The app still has
not opened a terminal or run a command, so no Ghostty screenshot is included.
