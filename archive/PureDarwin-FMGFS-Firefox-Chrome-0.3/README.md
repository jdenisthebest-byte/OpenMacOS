# PureDarwin Acer FMGFS v0.3 + Firefox/Chrome adapters

Incremental add-on to FMGFS v0.2. It adds a policy-aware Chromium page-render test and a repeatable same-payload benchmark against a locally generated Debian package. This is still an immutable userspace application image, not a kernel-mounted writable filesystem or a rebuilt PureDarwin disk image.

## Browser page failure diagnosis

The Chromium runtime on the benchmark host is Debian Chromium 144.0.7559.96. Its managed policy at `/etc/chromium/policies/managed/000_policy_merge.json` sets `URLBlocklist` to `["*"]`. Navigation to `file://`, `http://127.0.0.1`, and even `chrome://version` returns an organization-policy block (`net::ERR_BLOCKED_BY_ADMINISTRATOR`). The screenshot `POLICY-BLOCKED.png` shows the browser's policy page.

This is not a renderer/EGL failure and cannot be fixed safely in this environment by changing browser flags. No policy was changed or bypassed, and the browser sandbox was not disabled. The test harness now detects the wildcard blocklist and skips page navigation. In an administrator-approved environment without a wildcard URL block, it serves a static smoke page over loopback HTTP (never `file://`) and captures a screenshot through the local DevTools protocol.

Install the test-only Python dependencies (`pip install -r tests/requirements.txt`), then run as a normal user in a desktop session or Xvfb + D-Bus session:

```sh
xvfb-run -a dbus-run-session -- python3 tests/render_cdp.py /path/to/chromium --out render.png
```

Exit status 77 means the test was skipped because managed policy blocks all URLs. Do not remove or override managed policy merely to force this test to pass. The browser page has not been validated on PureDarwin/XNU or on the Acer hardware.

## FMG vs Debian package benchmark

`tests/bench_deb.py` benchmarks the exact same installed Linux Chromium runtime tree (`/usr/lib/chromium`) in two package formats:

- FMGFS v1, uncompressed, immutable indexed image.
- A locally generated `.deb` using `dpkg-deb` with zstd level 3.

The `.deb` is a local benchmark fixture, not an official Debian package download. The test repeats extraction three times, checks extracted tree contents against the source with SHA-256, and runs `chromium --version` from the source, FMG-extracted tree, and `.deb`-extracted tree. Results are in `BENCHMARK-DEB.json`.

Latest measured host results (not PureDarwin/XNU measurements):

| Metric | FMGFS v1 | Local `.deb` (zstd -3) |
|---|---:|---:|
| Package size | 352,490,231 bytes | 135,430,454 bytes |
| Package creation | 326.37 ms | 1,322.29 ms |
| Median extraction | 202.40 ms | 817.55 ms |
| Median tree SHA-256 verification | 237.16 ms | 245.69 ms |

In this run FMG packed about 4.05x faster and extracted about 4.04x faster, but its uncompressed image was 2.60x larger. Both extracted trees matched the source contents. Both extracted Chromium executables returned `Chromium 144.0.7559.96` with exit code 0. These are one host's three-run medians; storage cache and filesystem affect the result.

Reproduce:

```sh
python3 tests/bench_deb.py --source /usr/lib/chromium --repeats 3 --out BENCHMARK-DEB.json
```

## Existing FMGFS v0.2 behavior

FMGFS v1 format is retained for compatibility. It remains uncompressed and immutable. The Rust engine source has not yet been compiled on a Rust-enabled target host. Browser adapters package authentic locally supplied x86-64/universal macOS app bundles; they do not include Chrome/Firefox binaries or replace Gecko/Blink. Native macOS Chrome and Firefox execution on XNU remain unverified. The earlier Linux DEB/RPM GUI subsystem is retained under `previous-release/`.

## Safety and limitations

- FMG is not a kernel filesystem, FUSE mount, application sandbox, or writable system volume.
- FMG does not preserve extended attributes, ACLs, ownership, timestamps, or hardlink identity.
- Browser launchers do not disable sandboxing, TLS validation, site isolation, or GPU checks.
- Do not browse untrusted sites on an unverified experimental port.
- Radeon 610M acceleration and PureDarwin/XNU browser rendering remain untested.
