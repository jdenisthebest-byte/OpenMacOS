# v0.3 changes

- Diagnosed browser navigation failure as a managed Chromium `URLBlocklist: ["*"]`, not a renderer bug. Captured the policy-block page and recorded the observed `net::ERR_BLOCKED_BY_ADMINISTRATOR` result.
- Added a page-render harness that serves a local HTTP smoke page (never `file://`), uses loopback-only DevTools, refuses to run as root, preserves Chromium's sandbox, and skips cleanly when a managed wildcard URL block is present.
- Added a repeatable benchmark comparing the same 352,489,189-byte Chromium runtime tree packaged as FMGFS v1 and as a locally generated `.deb` using zstd level 3.
- Verified extracted tree contents by SHA-256 and checked the Chromium executable version from source, FMG extraction, and `.deb` extraction.
- Re-ran the FMG and browser-adapter regression suite: 37/37 tests passed.

No FMG disk format changes, Rust compilation, PureDarwin boot, native macOS browser launch, or Radeon hardware acceleration test is claimed in this release.
