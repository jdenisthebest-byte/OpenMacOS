# PureDarwin Acer A315-24P native touchpad bring-up, v0.1

**Experimental source patches; not a driver binary or a bootable image. No physical Acer tests have been performed.**

Target: Acer Aspire A315-24P, Ryzen 3 7320U / x86_64. Upstream revision inspected: `99fe95559ffbaaa229faa95feec76beff243694f` (main, 2026-12-04). The modified files' Git blob hashes are pinned in `tools/check_base.py`. Use an isolated test worktree, not your working OS tree. The existing Acer-specific image/source archive was not available in this session; no changes were made to it or to GitHub.

## 1. Identify the hardware first (Linux)

From Fedora, Debian, Zorin or another Linux installation on the actual Acer:

```sh
python3 tools/detect.py > acer-touchpad.json
```

No root needed for normal sysfs access. It reads cached ACPI identifiers, platform devices, I2C topology, HID IDs and cached report descriptors, input capability bitmaps, selected interrupt lines, and Linux sleep modes. It does not open `/dev/i2c-*`, evaluate AML methods, capture keyboard/touch activity, load a module, write sysfs or modify the machine. The only file created by the command is your explicitly redirected JSON report. Review it before sharing; serial numbers and HID unique IDs are omitted but topology and firmware versions remain. Missing entries mean unknown, not absent hardware.

Correlate `touchpad_candidates[].parent` with `hid_candidates[].parent`, I2C client and its adapter, then `firmware_node` / ACPI path. Confirm the actual ACPI HID/CID, controller ID, physical I2C address, HID vendor/product, report descriptor, IRQ type and Linux driver. Acer lists both ELANTECH and Synaptics for this model. Do not assume ELAN0524, any particular bus address, or a controller ID from another laptop. `PNP0C50` / `ACPI0C50` is the upstream ACPI discovery criterion, not a claim that the Acer exposes either. A PS/2-only or vendor-specific non-HID device needs another driver, not this patch.

Optional baseline: identify the event device using the JSON; run `sudo evtest /dev/input/eventN` (replace N with the detected touchpad; do not grab or select a keyboard). For one and two fingers record ABS_MT_SLOT, ABS_MT_TRACKING_ID and ABS_MT_POSITION_X/Y changes; button press/release if present. Stop with Ctrl-C. `libinput debug-events --device /dev/input/eventN` can separately verify Linux pointer and scroll behavior, if installed. Do not publish raw unrelated input. If precise `_CRS` and `_DSM` data are missing, inspect local ACPI tables with ACPICA tools (`acpidump`, `iasl`) on Linux; do not force AML evaluation or flash/modify firmware.

## 2. Patch scope

- `0001-native-i2c-guardrails.patch`: validate ACPI descriptor register range, address and MMIO range; guard unrecognized MMIO blocks, check disable/start, reject late abort and missing STOP, and disable the controller after transfer. Reject unsupported HID descriptor version, malformed/oversized input and failed power/reset. Clear poll dedup state on idle. Require explicit `pdi2chid_poll=1` for ACPI devices without a usable interrupt rather than falling back automatically. Controller match plist remains unchanged. AMDI0019 is intentionally blocked before accessing registers because its Linux match uses arbitration; no safe semaphore implementation is supplied. This guard is conservative and affects all AMDI0019 matches in the experimental kernel.
- `0002-experimental-native-gestures.patch`: keeps native digitizer events and adds an opt-in per-device translator in IOHIDEventDriver for ACPI-backed PDI2CHID touchpad collections. It outputs relative pointer deltas for one confident contact and 16.16 horizontal/vertical scroll for two confident contacts; uses stable contact identifiers, bounded normalized coordinates, subpixel residuals, no cursor motion during two-finger scroll, and reanchors on identity/count change, cancel, large discontinuity or >150 ms report gap. Diagnostic transition logs are bounded to 64 per instance, with no raw coordinates. No synthetic taps or click support is claimed. Existing button handling remains in IOHIDFamily; the compatibility path passes the collection button mask when moving. This is a simple fallback, not a full precision gesture driver.

Upstream x86 kernel collection already includes PDACPIPlatform, PDI2CFamily, PDDesignWareI2C, PDI2CHID and IOHIDFamily; do not add duplicates or reorder the list. The active IOHIDFamily Info.plist already matches digitizer usage page 13. The optional bridge assumes complete digitizer collection frames with reliable contact IDs, normalized fixed coordinates and confidence flags; hybrid/serial reports, missing confidence, palm tuning, clickpad buttons, pressure, feature report mode switching and three/four-finger gestures remain device-dependent. Raw collection delivery and desktop consumption are separate. Disable the bridge if the desktop already performs gesture translation (duplicate motion/scroll risk).

### Known blockers

1. Upstream `PDACPII2C.cpp` publishes ACPI I2C children without wiring their GPIO interrupt resources. This kit does not implement AMD GPIO IRQ routing. Poll only as an experimental fallback **after confirming this device tolerates idle reads**; the HID-over-I2C specification does not guarantee them. Do not blindly enable the global `pdi2chid_poll` flag on a machine with unknown I2C HID devices. Polling is 8 ms upstream; not a measured latency. A real IRQ path requires decoding GpioInt and controller mapping/polarity/trigger, and safe event-source hookup.
2. AMDI0019 arbitration/semaphore, ACPI power resources, bus timing and pinmux are unverified. AMDI0010/AMDI0510 matching is not proof of electrical compatibility. Do not guess register addresses or clock rates.
3. Platform suspend/resume is not implemented by this kit. Reviewed upstream PDACPIPower has the S5 halt path; no working S3/S0ix path was established. HID/controller PM state transitions, workloop quiesce before sleep, reinitialization after wake, HID power/reset acknowledgement and contact release must be engineered and tested when actual firmware/driver behavior is known. Reanchoring synthetic gestures after a timestamp gap is **not** hardware suspend/resume. Do not induce sleep if the base OS lacks a proven sleep/wake path.
4. We did not build/link the XNU kexts here (Nix toolchain unavailable), boot a patched image, or run the full source checkout apply check. Host tests exercise the identical gesture header and detector logic, not kernel dispatch or hardware. Patch hunk contexts were derived from the reviewed upstream source; a synthetic fixture confirms sequential patch mechanics only. `apply.sh --check` is the real checkout gate.

## 3. Integrate and build (on Linux Nix build host)

Keep your current Acer OS and boot media intact. Use a separate branch/worktree of the **existing** PureDarwin project if its file hashes match. To test upstream independently:

```sh
# From outside the kit directory. Requires network and an installed Nix toolchain.
git clone https://github.com/PureDarwin/PureDarwin.git PureDarwin-touchpad-test
cd PureDarwin-touchpad-test
git switch --detach 99fe95559ffbaaa229faa95feec76beff243694f
git switch -c acer-touchpad-v01
# Replace /path/to/kit with the extracted pd-acer-touchpad folder.
bash /path/to/kit/tools/apply.sh --check
bash /path/to/kit/tools/apply.sh --apply
git diff --cached --check
git diff --cached --stat
nix build .#kernel.kexts
nix build .#kc.default
nix build .#image-wayland
```

`--check` validates the five upstream file hashes and applies both patches to a temporary Git index, not the checkout. `--apply` stages the changes including the new header. This matters because Nix ignores untracked files. If there is a mismatch, stop and manually rebase the changes to your Acer branch; never force-apply. Review the diff before building. The project-specific image recipe may differ; retain your own desktop/app changes. Use the image's usual bootloader configuration and a one-time test boot entry, not firmware modification or a destructive disk write. Test VM boot/USB input first, then boot the separate external test medium on the Acer. VM generic input does not verify the physical I2C controller.

First boot with no extra flags: verify logs and no unintended polling. If the controller is supported and Linux/firmware evidence confirms the I2C HID device tolerates polling, use one-time `pdi2chid_poll=1`. Only after basic transport validation, test `pdi2chid_poll=1 pd_i2c_touchpad_gestures=1` to enable the fallback. Both flags are opt-in and global in scope (gesture translation checks ACPI I2C touchpad ancestry); keep an external USB mouse and keyboard. Verify with `sysctl kern.bootargs`. Remove flags on reboot or revert to your known-good image if anything stalls. No installation or live kext injection is performed by this kit.

## 4. Repeatable tests and evidence

Host logic tests (Linux, g++, Python 3 and git):

```sh
bash tools/run-host-tests.sh
```

Hardware test protocol: `tests/HARDWARE_TESTS.md`; result template: `tests/hardware-results.csv`. The native snapshot script is POSIX shell, reads registry/kernel logs, and can run on PureDarwin even if optional commands are absent. Copy it to the test OS via ordinary media and run with `sh`. Store output locally and review before sharing.

### Source references

- https://github.com/PureDarwin/PureDarwin/blob/99fe95559ffbaaa229faa95feec76beff243694f/src/Kernel/Extensions/PDDesignWareI2C/Info.plist
- https://github.com/PureDarwin/PureDarwin/blob/99fe95559ffbaaa229faa95feec76beff243694f/src/Kernel/Extensions/PDDesignWareI2C/PDDesignWareI2C.cpp
- https://github.com/PureDarwin/PureDarwin/blob/99fe95559ffbaaa229faa95feec76beff243694f/src/Kernel/Extensions/PDACPIPlatform/PDACPII2C.cpp
- https://github.com/PureDarwin/PureDarwin/blob/99fe95559ffbaaa229faa95feec76beff243694f/src/Kernel/Extensions/PDI2CHID/PDI2CHIDDevice.cpp
- https://github.com/PureDarwin/PureDarwin/blob/99fe95559ffbaaa229faa95feec76beff243694f/src/Kernel/Extensions/IOHIDFamily/IOHIDFamily/IOHIDEventDriver.cpp
- https://github.com/PureDarwin/PureDarwin/blob/99fe95559ffbaaa229faa95feec76beff243694f/src/Kernel/Extensions/PDACPIPlatform/PDACPIPower.cpp
- https://github.com/PureDarwin/PureDarwin/blob/99fe95559ffbaaa229faa95feec76beff243694f/nix/lib/kc-kexts.nix
- https://github.com/torvalds/linux/blob/master/drivers/i2c/busses/i2c-designware-platdrv.c (AMDI0019 arbitration match)
- https://www.acer.com/ca-en/support/product-support/A315-24P/NX.KDEAA.006/downloads
- https://puredarwin.org/handbook/targets/x86_64.html
- https://puredarwin.org/handbook/images/kernel-collections.html

Upstream notices remain intact. Modifications to existing files are intended to follow each file's upstream license; the new gesture header carries APSL-2.0 to accompany IOHIDFamily. No proprietary drivers/firmware included.
