# OpenMac offline app checks
All packages are official releases; the local manifest records each exact x86-64 executable's SHA-256. No VM workflow is verified by an archive or architecture check. The seven public packages are staged on the host, not installed on the Acer. See https://refyos.com/compatibility/ for attribution; its results are not OpenMac's.

| App | Core acceptance check | Separate checks |
|---|---|---|
| Firefox 161.0 | Local browser fixture reports OPENMAC_CANVAS_AND_JS_OK; second tab marker and reload work | acceleration in about:support, sound |
| TextMate 2.0.23 | Edit and save a disposable copy of UTF-8 canary, find text, reopen and compare bytes | bundles and helper processes |
| VLC 3.0.24 | Play 1080p MP4, pause, seek, resume, verify picture and record actual sound | full screen, software vs hardware decode |
| REAPER 7.86 | Import 440 Hz WAV, observe meter, save/reopen project, render PCM and verify duration and dominant tone | real device audio and low latency not implied |
| SwiftBar 2.1.1 b597 | Load executable local zsh plug-in, see menu marker, refresh, open preferences | menu bar interaction separate from process survival |
| Pika 2.0.3 | Basic Picker samples known 33AA77 swatch, then use pasted hex to verify clipboard | ScreenCaptureKit Pro Picker is a distinct feature |
| VS Code 1.147.0 | Open offline workspace without extensions, edit/save/reopen UTF-8 | extension host and integrated terminal independently |
| paletta | Needs author's public or user-provided build; then draw and export/reopen PNG | catalog and demo are not proof of available app bytes |
