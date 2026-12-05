# PureDarwin FMGFS + Firefox / Chrome / Chromium v0.5

## What's new
The userspace FMG engine now compresses and decompresses independent 4 MiB Zstandard blocks concurrently, while preserving the v2 on-disk format. Older v1 and v2 images still work. The new packer uses native Zstandard through ctypes; it combines block CRCs through native libz (with bytewise fallback), uses positional reads for thread-safe decoding, and writes directly from decompression buffers without a second whole-buffer copy. The bounded queue limits outstanding jobs to twice the worker count. Extraction still validates each block and whole-file CRC and publishes the destination only after verification. CRC is not authentication; browser installs retain trusted SHA-256 verification and snapshotting.

- Default: level 13, up to four workers. Use level 9 to build rapidly, or level 15 for smaller packages. Use `--workers 1` or `FMG_WORKERS=2` when RAM or CPU is constrained. No changes to browser security, profiles, sandbox or administrator policy.
- The compressed engine is Python + native libzstd/libz. The Rust v1 source is retained, not compiled here, and does not implement v2. No native XNU filesystem driver, browser binary or GPU patch was built in this release.

## Install and use
Requires Python 3.10+, native libzstd, and POSIX positional reads. Native libz accelerates checksum combination when available. The tested platform is Linux x86-64. PureDarwin execution is unverified. Use a trusted, current Chromium runtime with its shared libraries and desktop services installed. Browser binaries are not redistributed.

```sh
sh install-tools.sh
export PATH="$HOME/.local/bin:$PATH"
# Compact image, optimized extraction (slower packaging):
pd-chromium pack /usr/lib/chromium Chromium.fmg --level 15 --workers 4
# Substitute the actual independently trusted SHA-256 for the placeholder:
pd-chromium install Chromium.fmg --sha256 YOUR_TRUSTED_SHA256
pd-chromium run YOUR_TRUSTED_SHA256 --low-memory
# General archive commands:
fmg verify Chromium.fmg --workers 4
fmg unpack Chromium.fmg extracted --workers 4
fmg range Chromium.fmg chromium 0 64 > elf-header.bin
```
Use `--level 9` for fast packing, `--level 13` for the default balance, and `--level 15` for compact packages. The cache launches the installed runtime without decompressing or hashing the archive on every run. The Chromium launcher refuses native XNU execution pending sandbox validation and refuses root launch. Native Mach-O Firefox and Chrome bundle adapters remain in the archive, but are not newly verified on PureDarwin. See browser-specific README files.

## Measured results (Linux build host)
Same 352,489,189-byte Chromium runtime, 3 rotated warm-cache extractions per format, fresh destination each run. v0.4 and v0.5 level-9 images are bit-identical. All formats passed SHA-256 comparison of extracted files on their first measured run. DEB extraction is `dpkg-deb -x`, not full apt installation; FMG performs inline block/file CRC verification while DEB does not perform equivalent checks. Times are in-process extraction, not entire CLI or browser startup. Packing time is one run per format.

| Format | Bytes | Pack ms | Median extract ms |
|---|---:|---:|---:|
| FMG v0.4 L9 | 124343473 | 6645.536 | 769.274 |
| FMG v0.5 L9 | 124343473 | 2607.935 | 231.606 |
| FMG v0.5 L13 | 123263275 | 12256.629 | 220.507 |
| FMG v0.5 L15 | 122822257 | 16334.706 | 213.693 |
| DEB Zstd L6 | 126258116 | 4868.407 | 958.965 |

Level 15 is 65.2% smaller than the raw payload and 2.72% smaller than the benchmark DEB; median extraction is 4.49x faster than DEB. At equal compression level, v0.5 packs 2.55x faster and extracts 3.32x faster than v0.4. Higher levels take longer to pack. A separate four-worker CLI extraction peaked at 150580 KiB RSS (includes Python and buffers; not system page cache), and took 1.07 seconds end to end in that separate run. The default level-13 verified install took 481.522 ms; median cached launch preparation was 0.205 ms, excluding browser process startup. Chromium 144.0.7559.96 executed `--version` from the installed image; rendering and full browser startup were not revalidated. Earlier v0.4 navigation was blocked by administrator policy. This is not an Acer or native XNU benchmark.

## Tests and reproduction
50 tests passed, including concurrent unpack, deterministic compression, late-block corruption rollback, whole-file CRC verification and libz fallback. Run `python3 -m unittest discover -s tests -p 'test_*.py' -v`.

`benchmarks/V05-RESULTS.json` contains full timings; `benchmarks/V05-BENCHMARK.log`, `V05-TESTS.txt`, and `V05-RSS.txt` retain output. To reproduce with an installed Chromium runtime and dpkg-deb:

```sh
for format in old9 new9 new13 new15 deb; do
  python3 benchmarks/compare_v05.py /tmp/fmg-bench-new --build "$format"
done
python3 benchmarks/compare_v05.py /tmp/fmg-bench-new --runs 3 --output V05-RESULTS.json
```
Use a new scratch directory each time. This creates several hundred MB of temporary archives and a verified installed runtime. The benchmark uses the saved v0.4 engine `benchmarks/fmg_v04.py` for a real baseline. Historical v0.4 and older results are kept for context, not new measurements.
