# PureDarwin Ghostty runtime update 0.6

Use the **decompressed PureDarwin-Compat-Boot-0.5.img.zst** image
distributed just before this update. This is a small runtime patch, not a
replacement disk or a Ghostty installer. No Ghostty executable is
bundled; it was tested separately, unchanged, in a disposable VM.

On Linux with Python 3.11+, e2fsprogs, QEMU and OVMF:

```sh
zstd -dk PureDarwin-Compat-Boot-0.5.img.zst
python3 apply-update.py PureDarwin-Compat-Boot-0.5.img PureDarwin-Compat-0.6.img
bash boot-qemu.sh PureDarwin-Compat-0.6.img /path/to/OVMF_CODE_4M.fd /path/to/OVMF_VARS_4M.fd
```

The updater verifies the exact 0.5 image first, verifies every changed
file, and writes a **new** disk image. It does not target host devices or
modify the input. The launcher starts with fresh UEFI variables, disables
networking and keeps VM writes in a snapshot. At least 5 GiB free space is
recommended for temporary and output images in addition to the input.

The final lab results are in Evidence. No screenshot is included:
Ghostty is not yet opening a terminal. Microsoft and Reef application
work remain deferred.

Verified in the diagnostic PureDarwin VM: real Argon window lookups,
IOSurface color metadata, notification action/category registration,
SwiftUI styled text, and native AppKit view embedding/lifecycle. The
unchanged Ghostty progressed to a missing SwiftUI `ButtonStyle` type
witness and exited 134 before opening a terminal.

The exact import audit reports 84 of 654 strong SwiftUI imports matching
by name at this checkpoint. These are loader names, not a percentage of
SwiftUI functionality or proof of Apple's Swift ABI. No complete SwiftUI
graph, AppleScript service, or background compositor feature is claimed.
