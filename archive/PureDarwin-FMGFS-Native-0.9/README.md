# FMGFS v0.9 Native Extraction Edition

Target: 49 ms full extraction. **Not achieved.** The quickest tested median was 122.26 ms, with a fastest single run of 114.807 ms. This is an actual fresh-directory extraction of all 352,489,189 bytes of Chromium, not cached launcher preparation or partial extraction. Compact archives are byte-identical to v0.8. The optional C engine uses libzstd, libdeflate CRC32, a bounded four-worker queue across files and blocks, reusable buffers and direct positional output writes. The existing Python parser still validates the entire archive tree, bounds, paths and symlinks. Each native block is checked and the file CRC is combined from checked blocks. Only a fully extracted staging directory is published. Errors are fatal, never silently bypassed by retrying with a less strict path. Legacy v1 uses the Python reference reader.

## Build and use

On x86-64 Linux install a C compiler, Python 3.10+, native Zstandard and libdeflate development headers (for Debian: `build-essential libzstd-dev libdeflate-dev`; for Fedora: `gcc libzstd-devel libdeflate-devel`). The optional C native extractor is compiled at installation. No prebuilt binaries or browser runtime are included. On unsupported platforms or if the native library cannot load, the Python reference engine remains available. PureDarwin compilation and execution have not been verified; the retained Rust v1 source remains uncompiled and does not support the compressed formats.

```sh
sh install-tools.sh
export PATH="$HOME/.local/bin:$PATH"
# Same compact archive format and compression as v0.8:
pd-chromium pack /usr/lib/chromium Chromium.fmg --compact
# Faster mode, slightly larger (same v0.7 format):
pd-chromium pack /usr/lib/chromium Chromium-fast.fmg --level 15 --chunk-mib 4 --workers 4
fmg unpack Chromium.fmg output-directory --workers 4
# Opt out of the C backend for reference comparisons:
FMG_NATIVE=0 fmg unpack Chromium.fmg reference-directory --workers 4
# Trusted install and cached launch remain available:
pd-chromium install Chromium.fmg --sha256 YOUR_TRUSTED_SHA256
pd-chromium-fast run YOUR_TRUSTED_SHA256 --url https://example.org/
```

The native backend is a userspace package extractor, not a filesystem driver. Use independently obtained trusted SHA-256 for package installation. CRC is corruption detection, not authentication. See README-v08.md and FORMAT.md for format details and restrictions, including the private install directory assumptions. Browser sandbox protections are unchanged.

## Measured performance

5 rotated warm-cache runs per configuration, fresh output directories, AMD EPYC 9V74 Linux host with 4 CPU-equivalent cgroup quota and 4 GB cgroup RAM limit. All extracted files, paths and executable bits checked against the original outside timed interval. Actual tested Chromium 144.0.7559.96 runtime, same 352,489,189 bytes. Exact same FMG archives in each reference/native pair. No fsync, cold-cache or trusted-install SHA-256 cost included; FMG does verify CRC during extraction. DEB is a locally constructed zstd6 package of identical files, not an official distribution installer, and extraction does not perform equivalent CRC checks. Not an Acer or XNU benchmark.

| Configuration | Size bytes | Median ms | Best ms |
|---|---:|---:|---:|
| DEB zstd6 | 126258138 | 991.677 | 893.300 |
| Compact Python reference | 114220888 | 291.195 | 273.965 |
| Compact native | 114220888 | 168.513 | 143.970 |
| Fast Python reference | 122822257 | 183.089 | 164.637 |
| Fast native | 122822257 | 122.260 | 114.807 |

Compact native improved by 42.13% against the same-archive reference, and fast native by 33.22%. The compact archive size did not change. A further 59.92% reduction from 122.26 ms is required to reach 49 ms. Unpacking 352.49 MB in 49 ms would require more than 7.19 GB/s effective uncompressed output throughput, in addition to decoding and verification.

Two separately measured lower-compression experiments were not improvements: zstd1 / 4 MiB produced 153816974 bytes at median 127.278 ms, and zstd6 / 4 MiB produced 127598627 bytes at median 148.078 ms (five runs, same payload, same native extraction and full post-run integrity comparison). A direct mmap-output prototype with preallocation was also slower and was not included in this release. The best tested modes remain zstd15/4 MiB fast and zstd17/16 MiB compact. No claim about full browser launch or page rendering speed.

## Reproduce

```sh
cc -std=c11 -O3 -Wall -Wextra -Werror -fPIC -shared -pthread -D_FORTIFY_SOURCE=2 -fstack-protector-strong fmg_native.c -o libfmg_native.so -lzstd -ldeflate
python3 -m unittest discover -s tests -p 'test_*.py' -v
python3 benchmarks/compare_v08.py /tmp/fmg-bench-fresh --formats deb6 v07 compact --runs 1 --output baseline.json
python3 benchmarks/compare_v09.py /tmp/fmg-bench-fresh --runs 5 --output benchmark.json
```

93/93 automated tests passed with native extraction compiled and enabled, including seven new native tests. Benchmark logs, raw samples and prior source are included. This release retains the browser adapters and launch optimizations from v0.7/v0.8. Page rendering, actual browser startup acceleration and native PureDarwin support remain unverified.
