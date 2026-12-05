# PureDarwin Acer FMGFS v0.2 + Firefox + Chrome

Incremental add-on for the earlier experimental PureDarwin Acer project. Retains FMG v1 disk-format compatibility and the prior DEB/RPM GUI subsystem archive. This is an immutable userspace filesystem image and cached application launcher, NOT a bootable writable filesystem, full browser port or a rebuilt PureDarwin disk image.

## Install tools

Use Python 3.9+ and optionally Rust/Cargo 1.65+ on a Unix-like supported host. `./install-tools.sh` installs both launchers; with Cargo present it builds/tests Rust and checks Python/Rust interoperability offline. Without Cargo it uses the Python reference implementation. Set PATH to include `$HOME/.local/bin`.

```
./install-tools.sh
fmg pack my-directory my-app.fmg
fmg verify my-app.fmg
fmg unpack my-app.fmg fresh-output
fmg audit my-app.fmg fresh-output
python3 -m unittest discover -s tests -p 'test_*.py' -v
```

FMG v0.2 changes: 1 MiB reusable read buffers, sequential Python verification, Rust slicing-by-eight IEEE CRC32 instead of byte-by-byte CRC, cached reinstall with known expected hash avoids rewriting a full snapshot, installed tree byte-for-byte audit against a SHA-256-verified image, separate Firefox and Chrome stores/profiles, native Chrome and Chromium bundle handling including internal framework symlinks. The format remains FMGFS1. The Python audit command is used even when the Rust engine is installed. There is no claimed measured Rust speedup, because no Rust compiler was present and download DNS failed. The CRC algorithm's independent Python model matched the standard CRC32 oracle; this is not a Rust execution test.

## Browsers

For a genuine locally supplied x86-64 or universal Mach-O bundle, after validating its provenance and signature on a trusted machine:

```
pd-firefox pack /path/to/Firefox.app Firefox.fmg
pd-chrome pack '/path/to/Google Chrome.app' Chrome.fmg
pd-chrome install Chrome.fmg --sha256 SHA256_PRINTED_BY_PACK
pd-chrome audit INSTALL_ID Chrome.fmg
pd-chrome run INSTALL_ID --dry-run
pd-chrome run INSTALL_ID
```

Same install/audit/run commands apply to `pd-firefox`. `--low-memory` requests a 128 MiB disk cache cap in a separate profile by default; it is not a RAM cap. `--engine /path/to/fmgfs` before `pack` or `install` selects the compiled Rust implementation. Launch is permitted only on an unprivileged Darwin account. No browser executable, GPU acceleration or sandbox settings are patched. Chromium source build directions are in `chrome/README.md`; original Firefox source-build notes remain in `firefox/`. Neither browser is rebuilt from source here. For experimental browsers, verify process isolation, TLS, graphics, and updates before internet use. No claim of daily-driver security or hardware acceleration.

The installer hashes a private image snapshot for new installs. A known cached ID is hash-checked against the input without a duplicate snapshot; the cached tree itself can be checked using `audit`. Cache and audit use private, user-owned directories; do not modify cache contents concurrently or treat FMG as an application sandbox. Audit checks normalized mode, file contents and size, directory set and symlink targets, not macOS xattrs or signatures. See FORMAT.md for format limitations.

## Verification

- 37 host Python tests (25 original + 12 new) passed. Native browser fixtures contain synthetic Mach-O headers only.
- A real locally installed Linux Chromium runtime was packed into a 352,490,231-byte FMG, unpacked, and all extracted files audited. The extracted executable returned its version successfully. Both local page rendering diagnostics timed out; see captured JSON logs. Neither is a native XNU test.
- Rust toolchain absent, no Rust compilation/cross-engine execution performed; PureDarwin VM/boot/hardware not available. The Rust optimizations need validation on a compiler-equipped host.
- No actual Chrome or Firefox native launch, real native browser performance, Radeon GPU acceleration, VFS driver, writable mount, or PureDarwin boot image rebuild verified. No browser binaries are redistributed.

Next: compile fmgfs for the matching PureDarwin target, install in an unprivileged GUI session, test native Chrome and Firefox against real frameworks and subprocess APIs, then fix the observed failures. Keep ext4/APFS backing storage and use the userspace image format until a separately tested writable VFS exists.
