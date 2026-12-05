# Chrome / Chromium on PureDarwin

This adapter packages an authentic, locally supplied Intel or universal macOS Google Chrome.app or Chromium.app. It does not contain Google's proprietary browser, Google API keys, or a rebuilt Chromium binary. The native executable must have an x86-64 Mach-O slice. Internal framework symlinks and helper applications are preserved by FMG. Unlike the Firefox adapter, the main executable may contain spaces. Browser data lives outside the immutable package. The normal launch uses Chrome's existing security settings; the optional low-memory switch only requests a smaller disk cache.

## Native test sequence

On a trusted macOS machine verify the original signature before packaging (e.g. `codesign --verify --deep --strict /Applications/Google\ Chrome.app` for an authentic signed Google Chrome). Source and signature provenance are independent of FMG's checksum. On PureDarwin use a regular desktop account, not root, with Python 3.9+ and the needed XNU frameworks. The same steps can be performed with a supported x86-64 macOS Chromium build.

```
pd-chrome pack '/Applications/Google Chrome.app' Chrome.fmg
pd-chrome install Chrome.fmg --sha256 <printed-and-independently-verified-sha256>
pd-chrome audit <installation-id> Chrome.fmg
pd-chrome run <installation-id> --dry-run
pd-chrome run <installation-id>
```

Start with a local static page, then test multi-process rendering, text input, TLS certificate handling, downloads, sandbox behavior, WebGL and video. Do not browse untrusted sites on an unverified experimental port. Capture errors and compare missing symbols in AppKit, CoreGraphics, QuartzCore, IOSurface, Metal, Security, XPC, sandbox and process APIs. These are investigation targets, not confirmed missing implementations. Never use sandbox-disabling flags as a compatibility fix. Rebuild matching open-source Chromium if native dependencies need changes. Chromium's engine is largely C++, with some Rust dependencies; FMG is Rust source and is not a replacement for Blink or V8.

## Source build direction

Use Chromium's official macOS build instructions at https://chromium.googlesource.com/chromium/src/+/main/docs/mac_build_instructions.md on a supported build host and pin a supported revision. Example release GN configuration (verify against that revision's GN args):

```
is_debug = false
is_component_build = false
target_cpu = "x64"
symbol_level = 1
```

Build using the upstream documented `autoninja -C out/Release chrome` workflow after `gn gen out/Release`; package the resulting Chromium.app if the build succeeds. Keep standard sandbox and security configuration. PGO/LTO and browser performance require separate measurement, not assumptions. This source tree does not compile Chromium or provide a replacement browser. Native Chrome compatibility in PureDarwin remains unverified. The earlier Linux ELF GUI subsystem is retained in previous-release for a separate possible Linux Chromium route; Linux Chromium requires compatible Linux dependencies and syscall translation and is not verified through elftrans.

## Host diagnostic results

The test `python3 tests/host_chromium.py` packed the locally installed Linux Chromium directory into FMG, extracted it and audited the entire runtime. The extracted executable reported Chromium 144.0.7559.96 with exit status 0 on Linux. Sandboxed local HTML rendering timed out, including a separate software-only diagnostic. The captured errors include EGL/display and session D-Bus/font configuration issues. The tests did not establish the cause of the timeouts or prove browser rendering or sandbox correctness. Neither real Google Chrome nor native XNU Chrome was executed. See both JSON logs. Browser binaries are not included.
