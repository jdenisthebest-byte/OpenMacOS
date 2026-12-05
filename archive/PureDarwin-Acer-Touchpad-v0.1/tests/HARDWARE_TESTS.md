# Physical Acer acceptance protocol

All rows start NOT_RUN. Perform on an expendable test image with a USB mouse/keyboard, serial console if available, AC power, backup, and the exact build ID recorded. Keep the USB mouse unplugged during movement tests (or physically untouched) so it cannot be mistaken for the built-in device. Record a screen video or native event monitor where possible. Driver logs alone do not prove the UI moved.

## A. Baseline and transport

1. Boot Linux on the Acer, run `tools/detect.py`, record the I2C and HID IDs and native Linux event capabilities. Verify the correct physical device by moving it while observing `evtest` (no grabbing). If no I2C-HID path is present, mark BLOCKED and stop; do not guess IDs. If AMDI0019 is detected, mark BLOCKED by missing arbitration and stop. If idle polling behavior cannot be established, keep polling disabled and mark physical tests BLOCKED until IRQ routing is implemented.
2. On the Nix host run `apply.sh --check`, `--apply`, and the build commands in README; preserve actual command exit status and compiler logs. Reboot a VM first; verify normal USB input and no panics. This is VM smoke evidence only.
3. Boot the Acer test image without experimental flags. `sh native-snapshot.sh cold-no-flags > cold-no-flags.txt`. Check PDACPIPlatform logs show the actual ACPI path, register window, bus address and descriptor address. Confirm matches the Linux baseline. Check the expected no-poll diagnostic if IRQ is missing. No unexpected MMIO, panic or stuck controller.
4. Only when idle polling is confirmed safe, reboot with the one-time `pdi2chid_poll=1` flag. Capture `sh native-snapshot.sh cold-poll > cold-poll.txt`. Confirm IORegistry has PDDesignWareI2C, PDI2CDevice, PDI2CHIDDevice and the IOHIDEventDriver associated with the detected device; HID IDs match Linux. Run 3 cold boots. Confirm no controller abort storms, panics or recurrent reset failures; logs can be quiet on polling so absence alone is not evidence of success. If no native digitizer event is available, mark remaining rows BLOCKED.
5. Reboot with both opt-in flags to exercise fallback pointer/scroll. Capture `sh native-snapshot.sh gesture-start > gesture-start.txt`. Kernel log `PDTouchpad: contacts=... invalid=... move=... scroll=...` records transitions (up to 64 per driver instance, so reboot between test batches if the cap is reached). It confirms bridge input/output decisions, not pointer delivery. If native input handling already moves the cursor, repeat with the fallback disabled and use only one translation path.

## B. Motion, contacts, scroll and click

- M1: Rest hands off 30 s, then 10 slow horizontal and 10 vertical strokes each direction. Pass: visible cursor follows each stroke, stops when finger lifted, no idle drift and no incorrect direction. Capture input monitor if available and screen evidence. Repeat 3 times.
- M2: Move across the pad quickly then lift/reposition 20 times. Pass: no sudden cursor jump from recontact, no stuck drag, no motion on lift. Record observed failures / total.
- T1: One contact, add second, hold 2 s, move both, lift one, move remaining, release; repeat 10 times. Pass: driver reports 1/2/1/0 contact transitions (or native equivalent), no cursor jump at transitions; unique IDs from raw event monitor when available. A count alone does not verify independent tracking; record actual raw contact IDs if native monitor exposes them, otherwise mark independent tracking NOT_VERIFIED.
- T2: Two fingers move in opposite directions and cross contact positions slowly, repeat 10 times. Pass: no identity swaps in raw event evidence, no unexpected cursor motion. Pinch synthesis is not a feature of this prototype. If only aggregate counts are available, mark identity verification BLOCKED.
- S1: In a scrollable desktop view, 10 two-finger vertical strokes each direction. Pass: visible scrolling, consistent direction, no cursor movement or duplicate scrolling. Capture `scroll=1` native trace and UI evidence.
- S2: Repeat S1 with horizontal scroll in a horizontally scrollable view. Pass: correct axis, no vertical scroll when gesture is purely horizontal, no cursor motion. Slight diagonal motion can produce both axes by design.
- C1: 20 physical clicks and 10 press-and-drag trials, if supported by the hardware. Pass: one down and one up per click, no stuck button, drag moves the object. No click support is claimed from the gesture engine; record separately from motion. Taps, pressure, palm rejection, pinch and 3+ finger gestures are not release criteria for this prototype.
- I1: Leave idle for 10 minutes, then repeat M1/S1. Pass: no ghost motion/scroll, no repeated reset, movement still works. Record any observed CPU load (optional, not a benchmark).

Capture `sh native-snapshot.sh after-motion > after-motion.txt` and after each test batch. Logs may contain other system information; inspect before sharing. Keep build revision, flags, clock, and device IDs for comparison.

## C. Suspend/resume (blocked unless OS suspend is established)

Do not attempt actual sleep merely because a sleep menu exists. This upstream review did not establish S3/S0ix support. If platform sleep/wake is not already proven, enter BLOCKED in the CSV; report the exact reason. Do not use forced sleep, ACPI writes, or firmware modifications as workarounds.

If platform sleep is independently verified with a USB keyboard and safe wake mechanism, save files; choose the OS's supported sleep action manually. For each of 5 cycles:

1. Capture `sh native-snapshot.sh pre-sleep-N > pre-sleep-N.txt` (replace N with cycle number). Lift all fingers. Confirm M1 and S1 immediately before sleep.
2. Sleep 30 s, wake using supported button/key, not the touchpad. Record evidence of actual sleep and wake, not merely a dark display.
3. Capture `sh native-snapshot.sh post-wake-N > post-wake-N.txt`. Check same hardware path, no panic, no stale/stuck buttons. Measure elapsed time from visible desktop-ready to first successful movement (stopwatch or event timestamps; 2 s target, not measured).
4. Test 10 one-finger strokes and 10 two-finger scrolls, 5 physical clicks if C1 passed before sleep. Pass only if all work, no cursor jump, no stuck contacts, no reset/abort storm, no manual reload. If USB input works but touchpad fails, capture logs and mark FAIL; do not repeatedly force sleep.

Five cycles with zero failures, actual sleep evidence, correct UI response and driver status are required to mark the hardware suspend/resume test PASS. No physical result is included here.

## D. Classification

PASS = observed result with evidence; FAIL = attempted but did not meet criteria; BLOCKED = unmet dependency; NOT_RUN = not attempted; NOT_VERIFIED = partial observation insufficient. Record actual repetitions, observed failures, boot arguments, and evidence filenames in CSV. Synthetic tests must never be entered as Acer hardware results.
