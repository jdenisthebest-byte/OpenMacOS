# PureDarwin App Compatibility 0.8

This runtime update starts from the exact PureDarwin Compat Boot 0.5 image. It adds support used by Intel macOS app bundles and preserves the existing boot path. The download contains the update, sources and test evidence. App bundles are available from their respective developers.

## Boot the updated image

Use Linux with Python 3.11 or later, zstd, e2fsprogs, QEMU and OVMF. Allow about 5 GiB of free disk space for staging and output after decompression.

1. Download `PureDarwin-Compat-Boot-0.5.img.zst`.
2. Extract this update ZIP and run these commands in the update directory. Point both OVMF paths to the locations on your Linux system.

```sh
zstd -d --sparse PureDarwin-Compat-Boot-0.5.img.zst -o PureDarwin-Compat-Boot-0.5.img
python3 apply-update.py PureDarwin-Compat-Boot-0.5.img PureDarwin-App-Compatibility-0.8.img
bash boot-qemu.sh PureDarwin-App-Compatibility-0.8.img /path/to/OVMF_CODE_4M.fd /path/to/OVMF_VARS_4M.fd
```

The updater verifies the input SHA-256 and each installed file. It creates a new disk image and declines block device paths. QEMU runs with disposable disk writes, fresh UEFI variables and networking disabled.

## Verification

See `Evidence` for the complete launch output and per-app results. The test target was an AMD EPYC-Rome CPU model in QEMU. Acer laptop hardware and online app services require separate testing.

## Source

`Source` contains the modified code, the build inputs and the native test programs. `Source/BUILD.md` lists the upstream revisions and build prerequisites.
