# PureDarwin Acer FMGFS + Firefox port adapter v0.1

Experimental source add-on to the Acer PureDarwin project at upstream commit `4edd63a20f65ca941233ee7cd4da01fe5e4f0953`. This release adds an immutable, portable `.fmg` filesystem-image format, not a new bootable or writable kernel filesystem. It preserves the previous Linux GUI package subsystem in `previous-release/` and does not replace the original disk filesystem or rebuild the boot image.

## Install / test

Use Python 3.9+ and, for the Rust engine, Rust/Cargo 1.65+ on a Unix-like supported host. `./install-tools.sh` builds the engine if Cargo is available, runs Rust tests and checks interoperability. No crates are downloaded. If Cargo is unavailable, it installs the Python reference only. Add `$HOME/.local/bin` to PATH. On a host with Rust, use `cargo test --offline --manifest-path fmg/Cargo.toml` and `cargo build --release --offline --manifest-path fmg/Cargo.toml`. See `FORMAT.md`.

```sh
python3 tests/test_fmg.py
python3 tests/benchmark_fmg.py
# Run from the source folder:
python3 fmg.py pack ./my-directory ./my-app.fmg
python3 fmg.py verify ./my-app.fmg
python3 fmg.py list ./my-app.fmg
python3 fmg.py unpack ./my-app.fmg ./fresh-output
# If Rust is installed:
fmgfs list ./my-app.fmg
```

`fmgfs` supports pack/list/verify/unpack/cat. Indexed lookup avoids scanning file payloads, and the engine streams file contents in 128 KiB buffers; the index and link map consume additional memory. No compression or filesystem-wide mmap is used. These are design choices, not measured speed or RAM improvements over existing filesystems. The reference benchmark uses a synthetic bundle only. See `HOST-TESTS.txt` and `HOST-BENCHMARK.json`.

## Native Firefox packaging

Start with a locally supplied authentic Intel or universal macOS Firefox.app. Verify the original signature on a trusted Mac before packaging. Run on a regular user account, not the root desktop used by the previous Acer preview. The adapter requires Python 3.9+ on the target; install it first or use the built Rust engine to unpack manually.

```sh
./pd-firefox pack /path/to/Firefox.app ./Firefox.fmg
./pd-firefox install ./Firefox.fmg --sha256 SHA256_PRINTED_BY_PACK
./pd-firefox run INSTALL_ID --dry-run
./pd-firefox run INSTALL_ID
# Optional, separate profile and 128 MiB disk cache cap, not a RAM guarantee:
./pd-firefox run INSTALL_ID --low-memory
# Use the compiled Rust engine for pack/install instead of Python:
./pd-firefox --engine /path/to/fmgfs pack /path/to/Firefox.app ./Firefox.fmg
```

Install copies and hashes the archive, extracts it once into a private content-addressed app directory and checks Firefox's bundle ID and executable architecture. Subsequent launch by ID uses the cached app, even when the FMG image is absent. Profiles live separately. The executable is not rebuilt, and its sandbox settings are not weakened. The low-memory profile only caps disk cache; it does not guarantee lower browser RAM or faster pages. Do not use this experimental OS as a daily browser until its security, sandbox, TLS and update behavior is independently verified.

The Firefox source-build recipe is `firefox/mozconfig-puredarwin-opt`. It requests optimized Rust and standard optimized C/C++ builds, with optional PGO on a supported Intel macOS build host. The full Gecko tree is not bundled or compiled here. PureDarwin upstream reports stock Firefox running since October 2026; this does not establish compatibility with any arbitrary Firefox version or our Acer image. See `firefox/README.md`.

## Verified vs blocked

- Python FMG and simulated Firefox package/launch planning: tested by 25 host tests (Linux).
- Rust implementation and cross-engine tests: source provided, not compiled here (no Rust toolchain; apt update timed out).
- The sample `.fmg` contains example data, not an actual Firefox binary.
- No native Firefox launch, XNU FMG execution, actual browser performance, Radeon GPU acceleration, kernel mounting, or boot image rebuild verified.
- Next: compile the Rust engine for the PureDarwin x86_64 target with its compatible SDK/runtime, verify ABI and toolchain, run it in the VM, install a trusted Firefox.app, verify process sandbox/GUI/graphics and network behavior, benchmark startup and browsing on the physical Acer. Keep ext4 as the backing filesystem until a VFS driver and robust crash-recovery model are designed and tested.
