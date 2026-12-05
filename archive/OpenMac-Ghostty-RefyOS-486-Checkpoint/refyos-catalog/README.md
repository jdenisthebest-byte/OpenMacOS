# RefyOS compatibility queue for OpenMac

Source: [RefyOS Compatibility](https://refyos.com/compatibility/). The site's published list date was **December 3, 2026**. This snapshot was captured on December 5 UTC directly from the page's embedded catalog, rather than inferred from the page's JavaScript placeholder. The payload hash is recorded in `openmac-refyos-queue.json`. The snapshot is a planning artifact, not a compatibility claim.

| Scope | Count | Handling |
|---|---:|---|
| GUI applications | 38 | Test after the Ghostty gate |
| Standalone command-line applications | 13 | Test exact official Intel builds offline after the same gate |
| Built-in command tool rows | 10 | Keep as a separate base-system inventory; some rows represent multiple executables |
| Audio plug-ins | 17 | Keep separate: their tests require a working host and authorized vendor artifacts |

The 61 main rows contain 27 entries RefyOS marks working, 6 partial, 7 in progress, and 21 surveyed. The standalone app queue excludes the 10 preinstalled-tool rows, leaving 51 entries (17 works, 6 partial, 7 in progress, and 21 surveyed **on RefyOS**). Six of the 51 are Electron apps; those share a runtime workstream, not a shared pass. The audio-plugin entries list REAPER as their test host, and one row (TONE3000) also mentions a standalone format. It remains recorded once as a separately listed plug-in, rather than inflating the main app count.

**First milestone:** untouched Intel Ghostty opens its own terminal and executes an interactively typed command visibly. Ghostty does not appear in the captured RefyOS rows; it is tracked separately as the user’s first priority. No other apps were launched by this catalog pass, and no download, sign-in, installer, sandbox change, or vendor action is implied by a listed source. Verify Intel availability and acquire proprietary apps from an authorized official source. AppCommander has no source link in the catalog; Microsoft To Do points to the Mac App Store; one row does not specify release terms. These are explicit acquisition questions, not assertions that an app is unavailable.

Useful early separation once the Ghostty milestone is met:

- AppKit launch and native controls, followed by SwiftUI/Foundation, desktop permissions and integration, and the common Electron runtime.
- Offline CLI loader/version and a deterministic local operation before network or authentication.
- Media software decode, GPU acceleration, audio output, and plug-in hosting as distinct tests.
- Keep original binary hash, exact build and results for loader, visible window and real workflow separate. An import match, a running process, and a vendor screenshot do not qualify as a workflow pass.

Re-create from a fresh page snapshot if needed:

```sh
curl --fail --location https://refyos.com/compatibility/ --output refyos.html
python3 import_catalog.py refyos.html --captured-at "$(date -u +%FT%TZ)" -o openmac-refyos-queue.json
```
