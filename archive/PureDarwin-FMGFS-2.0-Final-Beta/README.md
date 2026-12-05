# FMGFS 2.0 Final Beta

FMG is an experimental userspace application-image format for the PureDarwin project. This release preserves v1/v2/v3 package compatibility, existing Firefox/Chrome/Chromium adapters, the compact Zstandard mode and the compiled Chromium launcher. It is not a kernel filesystem or a verified PureDarwin browser port.

## New features

- Native parallel integrity verification across all entries, combining per-block CRCs to verify complete files.
- Native indexed range reads, parallel decoding of intersecting blocks, direct decoding into the private result for complete blocks, and full CRC checks on every intersecting block. On CPython, a fresh uninitialized bytes object is filled before publication to avoid an extra result copy. Other Python implementations use a private bytearray.
- Automatic worker limits based on Linux memory and cgroup pressure; explicit `--workers` or `FMG_WORKERS` settings override the adaptive limit.
- Retains v0.9's direct-write full extractor unchanged after the experimental alternative showed a possible regression. The original parser still validates paths, offsets, links and size limits; failed native operations are not retried with weaker checks.
- 102 automated tests passed, including all 93 v0.9 tests and 9 new verification, range, corruption, bounds and memory-pressure tests. Installer compilation and installation succeeded on Linux.

## Measured results

Three rotated warm-cache runs, identical Chromium runtime files (352,489,189 bytes), identical FMG archives in both versions. Fresh extraction directories; all extracted file hashes and executable bits compared against the original outside timed intervals. Full verification includes block/file CRC checks. Range test requests 64 MiB from offset 8 MiB of Chromium executable, validates all intersecting blocks, and compares the output SHA-256 to original bytes. Four workers. No fsync, cold cache, trusted installation SHA-256 cost, actual browser startup, or page rendering measured. DEB is a local zstd6 archive of identical files, not a distro installer; DEB extraction does not perform equivalent CRC checks. Measurements are Linux host only (AMD EPYC 9V74, four CPU-equivalent quota), not Acer or PureDarwin.

| Operation | v0.9 median ms | 2.0 Final Beta median ms |
|---|---:|---:|
| Fast FMG full extraction | 137.664 | 117.466 |
| Compact FMG full extraction | 162.315 | 164.276 |
| Fast FMG full verification | 158.194 | 108.681 |
| Compact FMG full verification | 263.278 | 153.784 |
| Fast FMG verified 64 MiB read | 172.902 | 32.299 |
| Compact FMG verified 64 MiB read | 370.365 | 49.789 |

DEB full extraction median: 1238.414 ms. Fast FMG 122,822,257 bytes; compact FMG 114,220,888 bytes; DEB 126,258,138 bytes. No package size change from v0.9. Fast indexed reads improved by 81.3%, but the 49 ms full-extraction target remains unmet. Full extractor implementation is unchanged, so observed extraction timing differences should not be attributed to an algorithmic speedup. The compact range median is 49.789 ms; its best sample was 48.638 ms. The fast range median was 32.299 ms, with a worst sample of 50.731 ms. Do not conflate selective read timing with extraction or actual browser startup. See V20-RESULTS.json for all samples and V20-PROTOTYPE-RESULTS.json for the rejected extraction prototype.

## Install and test

On x86-64 Linux, install Python 3.10+, C compiler, libzstd and libdeflate development libraries (Debian: `build-essential libzstd-dev libdeflate-dev`; Fedora: `gcc libzstd-devel libdeflate-devel`).

```sh
sh install-tools.sh
export PATH="$HOME/.local/bin:$PATH"
fmg pack /usr/lib/chromium Chromium.fmg --compact
fmg verify Chromium.fmg
fmg range Chromium.fmg chromium 8388608 67108864 > chromium-slice.bin
fmg unpack Chromium.fmg extracted-chromium
pd-chromium install Chromium.fmg --sha256 YOUR_INDEPENDENTLY_TRUSTED_SHA256
pd-chromium-fast run YOUR_INDEPENDENTLY_TRUSTED_SHA256 --url https://example.org/
```

For the faster extraction profile, use `--level 15 --chunk-mib 4 --workers 4` instead of `--compact`. The installer builds native code locally. Python fallback is available via `FMG_NATIVE=0`. Only install trusted application images; CRC is corruption detection, not authenticity. Browser sandbox settings have not been weakened. No browser binaries are bundled.

Reproduce the final tests and comparisons from this directory:

```sh
cc -std=c11 -O3 -Wall -Wextra -Werror -fPIC -shared -pthread -D_FORTIFY_SOURCE=2 -fstack-protector-strong fmg_native.c -o libfmg_native.so -lzstd -ldeflate
cc -std=c11 -O3 -Wall -Wextra -Werror -fPIC -shared -pthread baseline-v09/fmg_native.c -o baseline-v09/libfmg_native.so -lzstd -ldeflate
python3 -m unittest discover -s tests -p 'test_*.py' -v
python3 benchmarks/compare_v08.py /tmp/fmg-bench-new --formats deb6 v07 compact --runs 1 --output /tmp/fmg-baseline.json
python3 benchmarks/compare_v20.py /tmp/fmg-bench-new --old-engine "$PWD/baseline-v09" --runs 3 --output /tmp/fmg-final.json
```

Remaining blockers: full extraction in 49 ms, native XNU execution, compressed Rust implementation (retained Rust source is v1 only and uncompiled), actual browser launch and webpage performance. No stable release or bare-metal compatibility claim is made.
