# PureDarwin FMGFS Nitro v0.7

This update reduces launcher overhead and avoids explicit browser prewarming under memory pressure. It retains the v0.5/v0.6 FMG v2 block compression, parallel decompression, integrity checks, package format, Firefox and Chrome adapters and Python Chromium CLI. It does not modify Blink, Gecko, kernel filesystems, browser sandboxing, administrator policies, or GPU drivers. Browser binaries are not included. Rust v1 remains uncompiled.

## New native Chromium fast launcher

`pd-chromium-fast.c` builds a small x86-64 Linux executable. It directly validates the installed runtime, installation ID, private store/profile directories, executable ELF header and required resource paths before passing a bounded set of arguments to Chromium with `execv`. It does not start Python, initialize compression, run shell commands, open a listener, or change security settings. A URL request may reuse an already-running Chromium profile through the browser's own singleton mechanism. It does not verify cached package contents on every launch; only use packages you trust and installed through `pd-chromium install` with a trusted digest. The source supports the common ASCII HTTP(S) URL subset (no credentials), `about:blank`, explicit normalized absolute stores, cache/profile settings, optional software diagnostic and new-window flags. Use the ordinary Python CLI for other valid URL forms, relative stores, packaging, installation, or other operations. No root execution. Dry-run output does not launch a browser.

```sh
sh install-tools.sh
export PATH="$HOME/.local/bin:$PATH"
pd-chromium pack /usr/lib/chromium Chromium.fmg --level 15 --workers 4
pd-chromium install Chromium.fmg --sha256 YOUR_TRUSTED_SHA256
pd-chromium warm YOUR_TRUSTED_SHA256 --auto
pd-chromium-fast run YOUR_TRUSTED_SHA256 --cache-mib 512 --url https://example.org/
# Preserve the same cache profile for subsequent opens. On low-memory systems:
pd-chromium-fast run YOUR_TRUSTED_SHA256 --low-memory
# No C compiler? Use the previous Python path:
pd-chromium run YOUR_TRUSTED_SHA256 --cache-mib 512 --url https://example.org/
```

The optional native launcher is built locally by `install-tools.sh` on x86-64 Linux when a C compiler is available; package ships the C source rather than a host-specific executable. On PureDarwin the native Mach-O Firefox/Chrome adapters are retained but not verified, and Linux Chromium execution via elftrans remains blocked pending sandbox verification.

## Adaptive warm mode

`warm --auto [--budget-mib N]` uses Linux MemAvailable, applicable cgroup v2 limits (including parents), and available memory PSI data. It skips if available memory is unknown, below 512 MiB, or measured pressure exceeds its conservative thresholds. Otherwise it caps reads to 8 MiB below 1 GiB, 16 MiB below 2 GiB, or 32 MiB above that (also bounded by the user's requested budget). No background service or automatic prewarming on browser launch. The available-memory snapshot is advisory and can change. Missing PSI does not imply zero pressure; unknown MemAvailable skips. Non-Linux systems without the Linux memory metrics will skip adaptive warming; explicit `warm` remains available. Disk cache size is not a RAM limit. No cache is deleted or profile switched automatically.

## Measurements

77/77 automated tests passed on this Linux host, including 60 previous tests, 11 C launcher parity/security tests and six memory-policy tests. Build and install smoke test passed. See `benchmarks/V07-TESTS.txt`.

The real installed `/usr/lib/chromium` runtime was packed, verified by SHA-256 during installation, and used for 24 interleaved full-process dry runs per version, using identical browser args, URL, and 512 MiB profile. The benchmark uses `/usr/bin/python3` for v0.6 to match the earlier benchmark. Median v0.6: 45.523 ms; median v0.7 native C: 1.091 ms (41.73x less time for the tested launcher path). No browser process or navigation was launched by this timing test. Raw samples: `benchmarks/V07-CLI-system-python.json`. The initial combined run timed out after package installation; separate timing completed. An earlier unusually slow virtual-environment Python run is retained in `V07-CLI-venv.json`, but excluded from the headline. Actual adaptive warming on the host read 32 MiB with approximately 2934 MiB headroom. No claim that warming improves launch time. All measurements are host-only, not Acer performance.

## Page-load benchmarking

Reuse a profile to retain browser-managed HTTP cache. A larger disk cache can help only cacheable repeat visits; it does not accelerate uncached page scripts or bypass server or browser cache policy. `benchmarks/page_v07.py` extends the optional page benchmark with first-contentful-paint (if available), same-origin resource transfer bytes and possible cache reuse signals. It is syntax-checked but not successfully run here. Real browser startup, rendering and page-load speed remain unverified due to prior display failures and managed URL restrictions. No new bypass or change was attempted.

```sh
python3 -m unittest discover -s tests -p 'test_*.py' -v
/usr/bin/python3 benchmarks/cli_v07.py --old /path/to/v06 --fast "$HOME/.local/bin/pd-chromium-fast" --store "$HOME/.fmg-chromium" --id YOUR_TRUSTED_SHA256 --output cli.json
# Normal unprivileged desktop; Playwright installed; only authorized URL:
python3 benchmarks/page_v07.py --store "$HOME/.fmg-chromium" --id YOUR_TRUSTED_SHA256 --url https://example.org/ --output pages.json
```

See README-v06.md, README-v05.md and FORMAT.md for older compression and packaging results. Compression is unchanged in this release; no new size or extraction claim.
