# OpenMac VM app compatibility

This matrix covers the 62 distinct app versions and tool entries requested for OpenMac. Tests used the original Intel executables where available and an offline x86_64 PureDarwin VM. Startup checks cover the specific operation listed. Acer laptop hardware, audio devices, network services and account sign-in require their own tests.

| App | Version | Result | Observed behavior |
| --- | --- | --- | --- |
| 1Password | 8.12.48 | Blocked | The Intel Electron executable stops at AVFAudio.framework. |
| AltTab | 11.10.2 | Blocked | The loader requires CoreTelephony. |
| AppCommander | 1.0 | Build needed | The exact 1.0 Intel bundle is still needed. |
| Bun | 1.4.5 | Workflow checked | Ran JavaScript and printed the expected value. |
| bzip2 | 1.0.8 | Workflow checked | Compressed and decompressed the input byte for byte. |
| Chromium | 161.0.8202.0 | Blocked | Both the version and unprivileged headless runs stop at /usr/lib/libsandbox.1.dylib. |
| Claude Code | 2.1.330 | Startup checked | Printed its version and command help. |
| CodeEdit | 0.3.6 | Blocked | The loader requires ExtensionKit. |
| Codex CLI | 0.172.0 | Blocked | The executable requires the Security constant kSecAttrKeyTypeAES. |
| CotEditor | 7.1.2 | Blocked | The loader requires StoreKit. |
| CotEditor | 7.1.3 | Blocked | The loader requires StoreKit. |
| curl | 8.21.0 | Workflow checked | Read a local URL and matched the content byte for byte. |
| Deno | 2.9.8 | Workflow checked | Ran the original executable and evaluated JavaScript offline. |
| Discord | 0.0.425 | Blocked | The Intel Electron executable stops at AVFAudio.framework. |
| Enchanted | 1.8.2 | Build needed | The 1.8.2 source release has no downloadable desktop binary in its release assets. |
| fd | 10.5.2 | Workflow checked | Found the expected file in an isolated directory. |
| Figma | 126.12.8 | Blocked | The Intel Electron executable stops at AVFAudio.framework. |
| Firefox | 161.0 | Startup checked | XPCOM loads and Firefox reports its version. Its Dock icon appears. The local HTML screenshot test reaches its time limit. |
| Ghostty | 1.4.0 | Blocked | The Intel 1.4.0 binary reaches SwiftUI.SafeAreaRegions.all in the experimental SwiftUI run. A terminal session has yet to launch. |
| GitHub CLI | 2.105.0 | Workflow checked | Printed its exact version and generated Bash shell completions. |
| Go | 1.27.4 | Workflow checked | Compiled a local source file into a nonempty object. A separate full build-and-run test hit its time limit. |
| gzip | file_cmds-479 | Workflow checked | Compressed and decompressed the input byte for byte. The file_cmds revision is unverified. |
| Hammerspoon | 1.1.1 | Blocked | The loader requires libxml2.2.dylib. |
| hdiutil | — | Absent | hdiutil is absent from the guest. |
| Hex Fiend | 2.18.1 | Blocked | The loader requires Tcl 8.5. |
| Homebrew | 7.0.16 | Startup only | The 7.0.16 release tree starts and prints its generic archive version banner. Package installation remains unverified. |
| HoRNet DoIn | 1.3.3 | Build needed | The 1.3.3 macOS distribution was unavailable to this test run. |
| ifconfig, ping, netstat, route, arp | network_cmds-741.100.2 | Workflow checked | All five native tools passed their loopback or routing-table checks. |
| IINA | 1.5.1 | Blocked | The CoreVideo additions load. FFmpeg now stops at VideoToolbox's kVTCompressionPropertyKey_DataRateLimits. |
| iTerm2 | 3.7.9 | Blocked | The loader requires libaprutil-1.0.dylib. |
| Itsycal | 0.15.15 | Blocked | The app now stops at -[MoTableView setFloatsGroupRows:]. |
| Itsycal | 0.29.0 | ARM64 release | The official 0.29.0 executable contains only an ARM64 slice. XNU rejected it on the Intel VM. |
| jq | 1.8.2 | Workflow checked | Evaluated JSON and returned the expected Boolean result. |
| KeepingYouAwake | 1.6.8 | Blocked | The loader requires NSDateComponentsFormatter. |
| Keka | 1.6.8 | Workflow checked | The original archive tool compressed and extracted bytes that matched. The ZIP and preferences windows were observed in the 0.9 VM. |
| LinearMouse | 0.13.0 | Blocked | The loader requires CoreBluetooth. |
| Maccy | 2.8.0 | Blocked | The loader requires SwiftData. |
| MacVim | 9.2.1252 (r184) | Blocked | The GUI stops at NSProtocolChecker. The bundled Vim executable requires libncurses.5.4.dylib. |
| Microsoft To Do | 2.169 (260306.1239) | Build needed | The exact Mac App Store bundle is still needed. |
| Microsoft Word | 16.114 | Blocked | Microsoft's full 26101123 release stopped at Quartz in the 0.9 VM. |
| MonitorControl | 4.4.0 | Blocked | The loader requires the OSD private framework. |
| MyGo Music | 0.1.25 | Blocked | The Intel app reaches its delegate and crashes while copying a block callback. |
| NetNewsWire | 7.2.1 | Blocked | The local CloudKit layer loads. The executable stops at Foundation's Data.range(of:options:in:). |
| Node.js | 26.13.1 | Workflow checked | Ran the original executable and evaluated JavaScript offline. |
| Notion | 7.46.0 | Blocked | The Intel Electron executable stops at AVFAudio.framework. |
| OmniFocus | 4.9.3 | Blocked | The developer-signed Intel release stopped at AVKit in the 0.9 VM. |
| opencode | 1.19.6 | Startup checked | Printed its version and command help. |
| OpenEmu | 2.4.1 | Blocked | The loader requires Quartz. |
| Pika | 2.0.3 | Blocked | The app now stops at _NSMaxValueBinding. |
| REAPER | 7.86.0_f6d0464 | Blocked | The loader requires libstdc++.6.dylib. |
| Rectangle | 2.0.5 | Blocked | The app now stops at _NSMaxValueBinding. |
| ripgrep | 16.0.0 | Workflow checked | Matched the expected line in a local file. |
| Sequel Ace | 6.1.0 (20117) | Blocked | The loader requires CoreTelephony. |
| Slack | 4.53.292 | Blocked | The Intel Electron executable stops at AVFAudio.framework. |
| Sloth | 3.6 | Window observed | The file-list window appeared in the 0.10 VM. Sample process and file rows were observed in the 0.9 VM. |
| Speedtest by Ookla | 1.29 | Build needed | The exact Mac App Store bundle is still needed. |
| Stats | 3.1.1 | Blocked | The loader requires WidgetKit. |
| sudo | 1.9.17p2 | Absent | sudo is absent from the guest. |
| SwiftBar | 2.1.1 | Blocked | The loader requires Intents. |
| Tailscale | 1.105.0 | Build needed | The exact 1.105.0 Intel build was unavailable to this test run. |
| tar (bsdtar) | 3.8.8 | Workflow checked | Created an archive and extracted matching bytes. The requested bsdtar revision is unverified. |
| Telegram for macOS | 13.2.0 | Blocked | The loader requires SceneKit. |
