# OpenMac OS

**Open source. Native ambitions. A new desktop for macOS applications.**

OpenMac OS is our independent operating system project, based on a fork of the upstream PureDarwin project. Our mission is to build a Darwin/XNU-based desktop capable of running macOS applications on compatible hardware.

> **Development status:** Experimental. This repository introduces the project; it does not yet contain a verified bootable release.

## Current application compatibility

Reported by the project developer; independent verification and reproducible test logs are pending.

| Application | Current status |
| --- | --- |
| Ghostty | Main interface launches; terminal sessions are not functional yet. |
| Keka | Runs smoothly in current reported testing. |
| Itsycal | Launches to its move-to-Applications prompt. |

## Snapshots

Actual developer VM screenshots from the early OpenMac OS / PureDarwin-based build.

### Itsycal launch test

Reaches the move-to-Applications prompt; full functionality is not established.

![Itsycal launch test](itsycal-launch.webp)

### Keka running

Compression settings and preferences windows render; the developer reports smooth operation.

![Keka running](keka-running.webp)

## Roadmap

| Area | Goal |
| --- | --- |
| Core | Darwin/XNU runtime, Mach-O loading, dyld and system services |
| Applications | Cocoa/AppKit, SwiftUI, EventKit, CloudKit and FinderSync compatibility |
| Graphics | AMD Radeon acceleration, compositing and display support |
| Hardware | Wi-Fi, Bluetooth, audio, touchpad, USB and power management |
| Desktop | An independent, modern desktop experience |
| Testing | Reproducible boot, application and hardware compatibility tests |

## Contributing

Open issues to propose improvements, report reproducible bugs or discuss compatibility. Include hardware details, build identifiers and logs where possible.

## Licensing and independence

OpenMac OS is an independent project, not affiliated with Apple or the upstream PureDarwin project. Upstream components retain their original licenses. Proprietary Apple frameworks are not included in this project page. Project code licensing will be documented alongside the source.

[Explore upstream PureDarwin](https://github.com/PureDarwin/PureDarwin)
