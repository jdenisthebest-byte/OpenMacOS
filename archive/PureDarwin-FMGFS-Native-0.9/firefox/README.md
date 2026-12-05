# Native Firefox port adapter

This is a packaging/launch adapter for a locally supplied Intel or universal macOS Firefox.app. It does not ship Gecko, replace Firefox's Rust/C++ rendering engine, or claim a new browser build. The PureDarwin upstream commit used by the Acer project reports unmodified macOS Firefox running on its Cocoa frameworks. That report is upstream evidence only, not a run on the Acer preview.

- https://github.com/PureDarwin/PureDarwin/blob/4edd63a20f65ca941233ee7cd4da01fe5e4f0953/README.md
- https://firefox-source-docs.mozilla.org/setup/macos_build.html
- https://firefox-source-docs.mozilla.org/performance/Benchmarking.html
- https://firefox-source-docs.mozilla.org/build/buildsystem/pgo.html

Use an official, supported, security-updated Firefox for Mac obtained from Mozilla, extract the .app on a trusted machine, and verify provenance and signing there. FMG is not a signature verification system. It does not preserve extended attributes, ACLs, ownership, timestamps or hardlink identity. Do not redistribute Mozilla's branded builds without respecting their distribution and trademark requirements.

The supplied mozconfig is an experimental source-build recipe, not a validated cross-build. Use Mozilla's supported build-host procedure and `./mach build` then `./mach package`; use an actual packaged app, not a symlink farm from an object directory. PGO is optional and needs a supported profiling host. Stock release Firefox already uses optimization; this is not a claim that our custom config beats stock Firefox. Do not disable security sandboxing, site isolation, certificate validation or WebRender checks. There is no browser-specific acceleration claim until tests pass on the physical device.
