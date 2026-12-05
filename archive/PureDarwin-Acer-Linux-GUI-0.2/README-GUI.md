# PureDarwin Acer Linux GUI support 0.2 (experimental)

This is a source update to the previous 0.1 DEB/RPM importer, not a rebuilt disk image. It uses the real pinned PureDarwin elftrans loader and the existing Argon/neuswc Wayland compositor or a running local X11 server. No Linux VM is added. Upstream source: https://github.com/PureDarwin/PureDarwin/tree/4edd63a20f65ca941233ee7cd4da01fe5e4f0953/src/Tools/elftrans . Upstream `net.c` and `syscalls.c` already contain AF_UNIX, sendmsg/recvmsg, shared memory and memfd compatibility. This patch does not claim to complete or independently validate those syscall implementations.

## Install and launch

The new `pd-linux` is a drop-in replacement for the previous Python tool. It still requires native Python 3.9+, ctypes/libarchive, and native elftrans plus elfaot in the running PureDarwin system. Copy it into your existing guest (normal account recommended), or apply the patches in order below.

```sh
pd-linux install myapp app.deb dependency1.deb dependency2.deb
pd-linux apps myapp
pd-linux check --gui auto myapp /usr/bin/app
pd-linux run --gui auto myapp /usr/bin/app
```

Use actual package filenames and the real ELF entry path. RPM uses the same commands with `.rpm` files in a separate profile. `apps` only lists metadata from `.desktop` files; it never executes the Exec command. Options to `check` and `run` must appear before the profile name. Program arguments come after the entry path.

For Argon, `--gui wayland` uses `WAYLAND_DISPLAY` and `XDG_RUNTIME_DIR` inherited from the active desktop, or the local defaults `/var/run/user/<uid>/wayland-0`. To specify the session explicitly:

```sh
pd-linux check --gui wayland --runtime-dir /var/run/user/0 --wayland-display wayland-0 myapp /usr/bin/app
```

Use the runtime path of your own account, not root's unless this is a disposable root-only test VM. `--gui x11 --display :0` selects an existing local X server instead. The launcher does not start an X server or Xwayland. `auto` prefers a Wayland socket, then X11. It will not automatically relaunch a crashed program on another display. Socket existence is checked, not a proof of protocol compatibility or access.

The launcher sets GTK, Qt and SDL backend variables, software-first rendering settings, per-profile XDG data/config/cache paths and a generated Fontconfig file. It strips inherited native library paths and toolkit plugins, and avoids inheriting the native D-Bus session. A single discovered Qt plugin tree and existing GLib schema cache are selected when available. Toolkit environment flags are not a driver implementation and some apps will ignore them. Package data must include matching Linux libraries, toolkit modules, schemas, fonts and resources. Hardcoded Linux paths and missing runtime-loaded plugins can still break programs. No automatic dependency solving, package scripts, GPU/DRI, audio, clipboard integration, D-Bus portal, XWayland, or native Dock registration is implemented here. `pd-linux` is not a security sandbox; never run unknown packages or use root for real apps.

## Test the guest in this order

On a trusted x86-64 Linux build host (Debian/Fedora with dpkg-deb installed), create private smoke-test packages:

```sh
python3 tools/acer/build-gui-smoke.py xmessage /tmp/pd-gui-xmessage.deb
# optional, needs matching development headers and pkg-config:
python3 tools/acer/build-gui-smoke.py wayland /tmp/pd-gui-wayland.deb
python3 tools/acer/build-gui-smoke.py gtk3 /tmp/pd-gui-gtk3.deb
```

Copy these local test packages into the guest. The helper stages the matching host glibc loader and libraries for the test ELF; it does not download or install packages. The generated package is for private tests, not redistribution. Xmessage needs a local X11 session, GTK3 supports either local backend; the Wayland probe tests a connection/roundtrip, not a window.

```sh
pd-linux install xmsg pd-gui-xmessage.deb
pd-linux run --gui x11 --trace 2048 xmsg /usr/bin/pd-gui-xmessage -title 'Linux on PureDarwin' -timeout 15 'X11 GUI smoke test' >xmsg.log 2>&1
pd-linux install wlprobe pd-gui-wayland.deb
pd-linux run --gui wayland --trace 2048 wlprobe /usr/bin/pd-gui-wayland >wayland.log 2>&1
pd-linux install gtkprobe pd-gui-gtk3.deb
pd-linux run --gui wayland --trace 4096 gtkprobe /usr/bin/pd-gui-gtk3 >gtk.log 2>&1
```

Use `--allow-root` only for trusted tests in a disposable root-only VM. Inspect each exit status, actual window mapping, visible text, keyboard/mouse handling and clean close. If the glibc direct-loader route fails inside elftrans, use upstream `stage_glibc.py` to investigate the PT_INTERP/patchelf approach on the build host before attempting any guest filesystem changes. This is still the main dynamic execution blocker; do not claim that applications work until they pass in XNU. Test Qt and more complex apps only after these smoke tests succeed. For GPU bring-up, validate native Mesa/Radeon first, then Linux DRM ioctl translation and Wayland dmabuf; software rendering is the initial target.

## Build integration

Apply to pinned upstream `4edd63a20f65ca941233ee7cd4da01fe5e4f0953` in this order:

1. `git apply PureDarwin-Acer.patch`
2. `git apply PureDarwin-Linux-Packages.patch` (the original 0.1 patch)
3. `git apply PureDarwin-Linux-GUI.patch` (incremental 0.2)

Use `git add` for new files before Nix builds. The existing 0.1 Nix/install overlay already copies pd-linux, so no compositor replacement or image-layout change is required. See README-Linux.md for the original 0.1 build instructions. Existing preview dependencies must be verified; the source update does not supply native Python or libarchive if they are missing. No disk image has been changed.

## Measured tests (Linux host only)

- `python3 tests/acer/test_pd_linux.py`: 11 original package tests pass.
- `python3 tests/acer/test_pd_gui.py`: 9 GUI tests pass, including real Xmessage windows from test DEB/RPM containers, a GTK3 window, a real libwayland-client/server roundtrip, session validation, desktop entry filtering and environment setup.
- DEB and RPM test fixtures use genuine payload encodings, not signed distro packages. GUI tests deliberately execute using the native Linux glibc loader, not elftrans. They demonstrate staging and environment behavior, not XNU ABI compatibility. Wayland tests do not exercise a real compositor's surface rendering.
- The local smoke DEB builder was exercised with xmessage, and the resulting dpkg-deb package successfully imported. GTK3/Wayland build helper variants require headers and were not exercised here.

See GUI-TESTS.txt and GUI-BUILDER-TEST.txt. No QEMU/KVM or live PureDarwin session was available. The actual XNU GUI milestone is pending. Do not present these host tests as a working Linux GUI application on PureDarwin.
