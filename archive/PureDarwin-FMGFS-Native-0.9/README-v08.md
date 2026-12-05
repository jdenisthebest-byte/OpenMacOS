# PureDarwin FMGFS Compact Edition v0.8

FMG v0.8 adds a lossless, indexed compact format to v0.7 Nitro. It preserves the browser adapters, native Linux C launcher, adaptive prewarming, install-cache checks, and previous archive formats. FMG is a userspace immutable package image, not a kernel filesystem or boot partition. The retained Rust v1 source has not been compiled or extended to read v2/v3; the compressed implementation uses Python and native libzstd. No browser binaries are distributed in this source archive.

## Build and use

Requires Python 3.10+, native libzstd, and optionally libz and a Linux x86-64 C compiler. For Linux Chromium use your locally installed, trusted Chromium runtime. Run real browser launches as an ordinary user with the desktop and browser sandbox intact.

```sh
sh install-tools.sh
export PATH="$HOME/.local/bin:$PATH"
# Balanced compact: level 17, 16 MiB blocks, two packing workers by default.
pd-chromium pack /usr/lib/chromium Chromium.fmg --compact
pd-chromium install Chromium.fmg --sha256 YOUR_TRUSTED_SHA256
pd-chromium-fast run YOUR_TRUSTED_SHA256 --url https://example.org/
# Retain v2 compatibility and faster measured extraction:
pd-chromium pack /usr/lib/chromium Chromium-fast.fmg --level 15 --chunk-mib 4 --workers 4
# Experimental higher-compression option (not benchmarked to completion):
pd-chromium pack /usr/lib/chromium Chromium-max.fmg --level 19 --chunk-mib 32 --workers 2
# Generic archive operations:
fmg pack my-directory MyApp.fmg --compact
fmg verify MyApp.fmg
fmg unpack MyApp.fmg output-directory
```

The compact flags are also available in the Firefox and Chrome Mach-O adapters. See README-v07.md for detailed launcher behavior and restrictions. On PureDarwin the new v3 reader and browser execution remain untested. V3 needs v0.8 or later readers; old v1/v2 reading remains supported. Compact output is opt-in; the default remains v2 level 13. Larger blocks improve compression at the expense of compression CPU time, memory and random-read amplification. Use 4 MiB blocks when extraction latency or read granularity matters. Use trusted SHA-256 and normal package provenance checks, not CRC as an authentication mechanism. Security sandbox settings remain unchanged.

## Measured comparison

Same 352,489,189-byte, 19-file Chromium 144.0.7559.96 Linux runtime packaged into FMG and a locally built DEB. Five fresh-directory extraction runs per format, rotated order, warm OS cache. Every extraction matched original file SHA-256, path tree and executable bits, checked outside the timed interval. FMG extraction includes internal CRC verification; dpkg-deb extraction does not do equivalent per-file CRC verification. The DEB uses Zstandard level 6, not xz or an official distribution package. Package creation is a single observed run per variant; the two formats use different compression levels and worker counts, intentionally representing their tested configurations, not a codec-controlled experiment. DEB input tree staging is excluded. FMG v0.7 baseline uses unchanged v2 level 15 encoding (same byte count as previous release).

| Format | Size bytes | Creation ms | Extraction median ms |
|---|---:|---:|---:|
| DEB zstd6 | 126258138 | 5783.539 | 1127.324 |
| FMG v0.7 zstd15/4 MiB | 122822257 | 19736.898 | 187.887 |
| FMG v0.8 zstd17/16 MiB | 114220888 | 70145.076 | 321.584 |

Compact is 7.00% smaller than the tested v0.7 archive, 9.53% smaller than the tested DEB and 67.60% smaller than the original files. Extraction is about 3.51 times as fast as DEB, but takes 1.71 times as long as v0.7. Packaging takes substantially longer. Stronger DEB compression or different codecs may beat these sizes; level 19/32 MiB FMG and level 17 DEB builds were not completed, so there are no measured claims for them. The original packing run was stopped after the first three archives completed to prioritize extraction testing.

Direct actual Chromium `--version` invocation, 15 interleaved repetitions with one warmup per format: FMG median 31.044 ms, DEB median 30.453 ms. No demonstrated executable startup speed advantage for the compressed FMG after extraction; the payload is identical. Neither test measures graphical startup, page speed, or PureDarwin/Acer performance.

86/86 automated tests passed (77 regression tests and nine new compact tests). Results and raw logs are under benchmarks/.

## Reproduce

```sh
python3 -m unittest discover -s tests -p 'test_*.py' -v
python3 benchmarks/compare_v08.py /tmp/fmg-bench-new --formats deb6 v07 compact --runs 5 --output benchmark.json
python3 benchmarks/launch_compare_v08.py --fmg /tmp/fmg-bench-new/compact.fmg --deb /tmp/fmg-bench-new/deb6.deb --output version.json
```

Use a fresh work directory. The optional `--formats max deb17` runs additional expensive comparisons, not included in the results here. See FORMAT.md for the v3 binary format and limitations. Browser page rendering is still not verified due to previous host restrictions. Native XNU and Rust support are not verified.
