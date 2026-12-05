# PureDarwin for Acer Aspire A315-24P

This preview uses PureDarwin build 834, commit `4edd63a20f65ca941233ee7cd4da01fe5e4f0953`. It boots XNU directly into the Argon desktop. The image uses the upstream Radeon 610M firmware and adds the Acer radio report, an application installer, InstaDock and a port of the pearOS Text Editor. See [PureDarwin's notices](https://github.com/PureDarwin/PureDarwin/blob/4edd63a20f65ca941233ee7cd4da01fe5e4f0953/NOTICE), [InstaDock](https://github.com/hariel1985/pd-instadock/tree/797014a7d859deb5b7dce0dc6b0479cb53433c2e) and [pearOS BSD apps](https://github.com/pearOS-bsd/apps/tree/43eed993e8d45c657ef5d79aaff766c4f1971c52).

## Boot

Check the compressed image with `sha256sum -c PureDarwin-Acer-A315-24P-preview.sha256`. Extract it with `zstd -d PureDarwin-Acer-A315-24P-preview.img.zst`. Write the resulting `.img` to a spare USB drive or external SSD using a disk imager's raw image mode. This writes over the selected drive. Boot that drive in UEFI mode with Secure Boot off. This developer preview opens the desktop as root and stores changes on the boot drive's ext4 partition. An external SSD is preferable for testing desktop responsiveness and app launches.

## Wi-Fi and Bluetooth

Run `pd-radio-check` in Terminal. It reports PCI Wi-Fi and USB Bluetooth separately. It also checks whether PureDarwin's `wifiutil` sees a usable wireless interface, without printing saved Wi-Fi names or addresses.

The Acer's internal Wi-Fi is MediaTek MT7902 `14c3:7902`. This build can report that device but has no driver for Wi-Fi association or DHCP over it. The PureDarwin handbook documents tested WPA2 connectivity with a Realtek RTL8192EU USB adapter. Check the chipset of the specific adapter. The build has no native Bluetooth pairing, audio or controller firmware upload support. Use the USB ID from `pd-radio-check` to identify the Bluetooth controller before writing or selecting a driver. [PureDarwin hardware status](https://puredarwin.org/handbook/status.html)

PureDarwin includes amdgpu and the AMD Mendocino firmware. The emulated USB boot uses its UEFI framebuffer. Radeon acceleration, touchpad behavior, audio and suspend still need a test on the physical laptop.

## macOS apps

Extract a downloaded ZIP if needed. Right-click an empty part of InstaDock and choose **Install macOS App…**. Select the local `.app` and choose **Open App** after installation. The Dock's preferences can pin apps installed to `~/Applications`.

The same installer is available in an Argon Terminal window.

```sh
pd-app check "/path/to/App.app"
pd-app install "/path/to/App.app"
pd-app run "$HOME/Applications/App.app"
```

Use `--system` with `install` to copy into `/Applications`. The installer checks the app's declared executable and accepts x86_64 Mach-O apps and universal apps with a valid x86_64 slice. It stages copies on the same filesystem and refuses to replace an installed app. It does not execute code during installation. Launch depends on the app's framework and driver requirements. This Ryzen preview has no translation for ARM-only apps and does not install package scripts or mount DMG files.

## Rebuild

Apply the patch to the pinned PureDarwin source and run `nix build .#image-acer` from the checkout for a source build. To reproduce the overlay on the tested upstream binary instead, use Python 3, zstd and e2fsprogs on Linux.

```sh
python3 tools/acer/build-preview.py \
  puredarwin-wayland-26.5.20261202.1956.4edd63a-x86_64.img.zst \
  PureDarwin-Acer-A315-24P-preview.img
```

The overlay builder verifies the original archive and ext4 filesystem. It writes a new image file. [Upstream image and provenance](https://hydra.lab004.dev/build/834)

Pass `--dock` with the built InstaDock bundle, `--pear-editor` with the built pearOS Text Editor bundle and `--coreservices` with the rebuilt PureDarwin CoreServices executable to include those components. The **Install PureDarwin…** menu opens PureDarwin's system installer when its app is present, such as on a dedicated installer build. The preview is a bootable disk image for external-drive testing.
