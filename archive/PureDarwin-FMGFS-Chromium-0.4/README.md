# PureDarwin FMGFS + Firefox / Chrome / Chromium v0.4

## What changed
- Default FMG format v2: compact Zstandard level 9, independent 4 MiB blocks, raw fallback, bounded streaming, indexed range reads, CRCs per block and per file. Level 6 is optional for faster packing. Legacy raw v1 read and pack support remains.
- Dedicated `pd-chromium` adapter for trusted x86-64 Linux Chromium runtime trees, verified package installation and content-addressed cache, persistent private profiles and optional 128 MiB disk-cache limit. It starts the already-installed binary without reading, hashing or expanding the image again. No security flags are disabled. Software rendering is an explicit diagnostic option only.
- Native Intel Mach-O Firefox/Chrome adapters preserved. The default Python image engine now supports both formats. No browser source or XNU kernel driver has been rebuilt. Native Chrome/Chromium rendering and GPU acceleration on XNU remain unverified; the Linux Chromium adapter refuses real launch on Darwin pending sandbox validation. A Linux package is not a native Mach-O browser port.

## Run locally (Linux, or package tools on PureDarwin when Python and libzstd are available)
`python3` 3.10+ and a native `libzstd` discoverable by ctypes are required. Linux Chromium execution requires a non-root session with the appropriate Chromium shared-library dependencies, fonts and desktop services already installed. Do not disable the Chromium sandbox. Use a current, supported Chromium package from your distro; the tested host version is not a recommendation for browsing. This archive does not redistribute the browser binaries, just the tooling. Rust v1 source is retained for compatibility; no Rust compiler was available and v2 has not been ported to Rust yet.

```sh
sh install-tools.sh
export PATH="$HOME/.local/bin:$PATH"
pd-chromium pack /usr/lib/chromium Chromium.fmg
# Use the SHA-256 reported by the pack command (verify provenance independently).
pd-chromium install Chromium.fmg --sha256 YOUR_TRUSTED_SHA256
pd-chromium run YOUR_TRUSTED_SHA256 --low-memory
# Explicit software-rendering diagnostic, not the default:
pd-chromium run YOUR_TRUSTED_SHA256 --software
fmg verify Chromium.fmg
fmg range Chromium.fmg chromium 0 64 > elf-header.bin
```

For native macOS .app bundles (trusted, x86-64 slice), use `pd-firefox pack Firefox.app Firefox.fmg`, `pd-chrome pack Chromium.app Chromium-Mac.fmg`, then `install` and `run` with the ID. Native adapter tests use fixtures only; compatibility is not confirmed on XNU. See existing browser adapter CLI help. Do not use the legacy Rust engine override for v2 images.

## Host benchmark
`benchmarks/RESULTS.json` records medians of 3 extraction runs per format using byte-identical `/usr/lib/chromium` payloads (352,489,189 bytes). FMG includes CRC checks during extraction; DEB extraction uses dpkg-deb -x, not apt installation. Extracted files were SHA-256 compared outside timings. Warm OS file cache, fresh destination each run, one build host, not Acer or PureDarwin. Packing measurements in `PACK-TIMES.txt` are single runs from the same image creation session. The first combined run exceeded its tool timeout during repeated byte auditing; `recheck.py` completed the extraction timing and byte audit using the exact same archives. Cache preparation and range read measurements are not browser launch or page-load measurements.

`benchmarks/CHROMIUM.json` records an audited extraction of the actual Chromium 144.0.7559.96 binary and a successful version query, plus DevTools readiness after about 1.41 seconds in a fresh Xvfb/X11 software-rendering diagnostic session. The browser explicitly rejected the test data URL with ERR_BLOCKED_BY_ADMINISTRATOR. No policy change or sandbox disabling was attempted. Fontconfig and UPower messages also appeared. No successful page-render claim. See `benchmarks/chromium_smoke.py` for rerunning in an environment which permits the local test page.

`benchmarks/TESTS.txt`: 44 tests. Run `python3 -m unittest discover -s tests -p 'test_*.py' -v`. `benchmarks/compare.py` can build comparison archives from your own runtime; `benchmarks/recheck.py` retimes existing archives. Historical v0.3 logs under results/ are not current results.
