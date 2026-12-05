# PureDarwin FMGFS Speed Edition v0.6

This release keeps v0.5's parallel Zstandard image format and adds a lightweight browser launch path. It does not modify Chromium's Blink or Firefox's Gecko engine, or install a native XNU filesystem driver. The compressed engine remains Python plus native libzstd/libz. Rust v1 is retained, uncompiled.

## Startup and repeat visits
- Lazy-load the compression/extraction engine only for package operations. Ordinary run/warm requests do not load FMG or initialize its Zstandard bindings.
- Launch installed, previously SHA-256-verified packages directly; do not rehash or decompress the image at launch.
- Open a URL in the existing Chromium/Chrome profile. Chromium's native singleton mechanism may forward the request to an already-open process; leave it open for that fast path. No additional background daemon or network listener is installed. Firefox has an explicit experimental `--reuse` option instead of `-no-remote`.
- Optional `--cache-mib 512` uses a dedicated persistent disk-cache profile, with a bounded 64–1024 MiB setting. The default browser-managed cache is unchanged. `--low-memory` selects a separate 128 MiB disk cache profile. These are disk-cache limits, not RAM limits, and a larger cache does not make an uncached page or its JavaScript faster. Servers and browser policies still determine whether resources are cacheable. Using the same profile on repeat visits preserves browser caches. Close a running browser before changing its cache configuration.
- Explicit `warm` reads a limited amount of installed executable/resource data into the OS page cache (default 32 MiB, maximum 64 MiB), no profile data or remote URLs. This may help on slow storage but has no proven cold-start benefit. Do not use it automatically under memory pressure.
- No changes to browser sandboxing, TLS verification, site isolation, GPU defaults, administrator policies, or DNS settings. User-supplied URLs are passed as a single validated argument, not shell commands.

## Usage
Requires Python 3.10+, libzstd for package operations, and a trusted browser bundle/runtime. Browser binaries are not included. Linux Chromium requires a working desktop, libraries, and sandbox, and refuses root or XNU execution until that sandbox is validated. Native Mach-O browser adapters remain unverified on our PureDarwin image.

```sh
sh install-tools.sh
export PATH="$HOME/.local/bin:$PATH"
pd-chromium pack /usr/lib/chromium Chromium.fmg --level 15 --workers 4
pd-chromium install Chromium.fmg --sha256 YOUR_TRUSTED_SHA256
pd-chromium warm YOUR_TRUSTED_SHA256 --budget-mib 32
pd-chromium run YOUR_TRUSTED_SHA256 --cache-mib 512
# Use the same package and cache profile for later requests:
pd-chromium run YOUR_TRUSTED_SHA256 --cache-mib 512 --url https://example.org
# Low-memory alternative:
pd-chromium run YOUR_TRUSTED_SHA256 --low-memory
# Firefox's native-instance reuse is experimental on PureDarwin:
pd-firefox run YOUR_FIREFOX_ID --cache-mib 512 --reuse --url https://example.org
```

## Verification and measured limitations
- 60/60 automated tests pass, including the 50 v0.5 tests and ten launch/cache/security regression tests. See `benchmarks/V06-TESTS.txt`.
- Linux host, `/usr/bin/python3`, same installed Chromium 144 runtime and profile, 24 interleaved full `--dry-run` launcher processes per version: median v0.5 59.867 ms; v0.6 43.630 ms (27.1% less launcher overhead). This is not full browser startup, page rendering, or a benchmark on the Acer. Raw samples in `benchmarks/V06-CLI.json`.
- A real unprivileged X11 Chromium startup experiment was attempted with fresh profiles, sandbox intact, and a software rendering diagnostic; the experiment timed out without a valid window-readiness result. Logs are included. Native instance reuse, full startup latency, and page load improvements remain unverified. A pre-existing managed browser URL block policy prevents the page-navigation test; it was not changed or bypassed. No page-load speedup is claimed.
- Prior compression measurements (not remeasured in v0.6): identical 352,489,189-byte Chromium payload, FMG level 15 122,822,257 bytes and median extraction 213.693 ms; DEB 126,258,116 bytes and 958.965 ms. See `README-v05.md` for methods and caveats. The FMG on-disk format is unchanged.

## Reproduce
```sh
python3 -m unittest discover -s tests -p 'test_*.py' -v
python3 benchmarks/cli_v06.py --old /path/to/v05 --store "$HOME/.fmg-chromium" --id YOUR_TRUSTED_SHA256 --output cli.json
# Run in a properly configured desktop as a normal user. This diagnostic uses
# a disposable profile; it stops rather than bypassing blocked URLs.
python3 benchmarks/page_v06.py --store "$HOME/.fmg-chromium" --id YOUR_TRUSTED_SHA256 --url https://example.org --output pages.json
```
The optional page benchmark requires a Playwright Python client and permission to access the chosen page and use the local diagnostic interface. It records first/repeat navigation, load timing and response transfer sizes. It has been syntax-checked, not executed successfully here. `benchmarks/launch_v06.py` is the separate X11 window-readiness harness; results require a functional desktop. None of these scripts disable the sandbox or bypass policy. See `README-v05.md`, `FORMAT.md` and the browser-specific documentation for the package engine and older release details.
