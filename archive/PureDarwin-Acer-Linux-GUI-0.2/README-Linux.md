# PureDarwin Acer Linux package preview 0.1

Target: original Acer build 834, PureDarwin revision `4edd63a20f65ca941233ee7cd4da01fe5e4f0953`. This is an add-on to the existing source archive, not a rebuilt disk image. Existing macOS installer and desktop patches remain unchanged.

## Install on the running developer preview

The standalone `pd-linux` file is Python 3 source, using native libarchive through ctypes. It requires Python 3.9+ with ctypes and libarchive (AR, tar, cpio, RPM and the relevant compression filters). Verify the guest supplies those. If libarchive is not found, use `PD_LINUX_LIBARCHIVE=/absolute/path/to/libarchive.dylib` after installing a trusted Darwin build of libarchive. `elftrans` and its `elfaot` companion must be built from the pinned PureDarwin source. They are not bundled here. Test using the upstream native binaries first:

```sh
/usr/bin/elftrans /usr/share/elftrans/hello-linux
```

Copy `pd-linux` to the VM, run `chmod +x pd-linux`, then as a normal user:

```sh
./pd-linux install debian-app app.deb dependency1.deb dependency2.deb
./pd-linux check debian-app /usr/bin/app
./pd-linux run debian-app /usr/bin/app
./pd-linux install fedora-app app.rpm dependency1.rpm dependency2.rpm
./pd-linux check fedora-app /usr/bin/app
./pd-linux run fedora-app /usr/bin/app
```

Use actual package filenames and the real executable path. Include a matching x86-64 glibc loader and libraries in dynamic application package sets. `check` prints the proposed elftrans command and detects a missing interpreter. It does not resolve all DT_NEEDED entries. The pinned loader supports ELF execution, but not a separate Linux root option; this version tries glibc's direct loader invocation with `--library-path`. Unlike upstream's `stage_glibc.py` strategy (patching the PT_INTERP with patchelf), direct-loader mode needs validation in XNU. It was exercised against glibc on Linux only. Static binaries are simpler first targets. The loader does not make every Linux syscall work. `run` refuses execution on Linux and refuses root by default; the existing preview logs into root, so use a normal account or explicitly add `--allow-root` after `run` for a trusted test in a disposable VM. Never execute untrusted packages in this developer preview.

## Rebuild integration

From a checkout pinned to the upstream revision above, apply `PureDarwin-Acer.patch` first (from original source archive), then `PureDarwin-Linux-Packages.patch`. Add new files to git before `nix build .#image-acer`. The new script is copied by the existing `tools/acer/build-preview.py` image overlay builder too. It does not add a native libarchive package or elftrans to an image where those are absent. The pinned elftrans build definition is `nix/pkgs/apple/elftrans.nix`; check the image actually includes elftrans and elfaot. Rebuild the matching packages if necessary. No disk writes or VM boots were performed here.

## Isolation and limitations

Each install creates a new profile in `~/Library/Application Support/PureDarwin/LinuxApps` (or a custom `--store`) and stages package files before publishing. Debian and RPM sets are kept separate. Install will not execute postinst, RPM scriptlets, triggers, services, or privileged operations from the package. Archive traversal, links outside the profile, writes through symlink parents, duplicate files, hardlinks, and special files are rejected. Setuid/setgid and sticky bits are discarded. Absolute symlink targets are converted into profile-relative links. Package payload size is limited to 2 GiB per profile. SHA-256 manifests identify imported package files; this is NOT signature verification. Only import packages obtained from trusted sources. Package files are not mounted as a chroot and runtime execution is NOT a security sandbox: applications can access the host with the launching user's permissions. Scripts, hardcoded paths, library fallback into host paths, kernel services, Linux-specific ioctls and graphical integration remain limitations. There is no dependency solver, package metadata database, signature validator, automatic upgrade, scriptlet execution, or installer GUI in this version. To add dependencies, create a new profile with the complete package set; existing profiles are not overwritten. A package that installs successfully is not guaranteed to run.

## Tests

`python3 tests/acer/test_pd_linux.py` on Linux with GCC, Python and libarchive. Includes a synthetic RPM container with valid gzip/newc payload but minimal metadata (not a signed distribution RPM), and synthetic DEB payloads. Static and dynamic fixture ELF binaries executed on the Linux test host only, not on XNU. `HOST-TESTS.txt` records the measured test results. See https://github.com/PureDarwin/PureDarwin/blob/4edd63a20f65ca941233ee7cd4da01fe5e4f0953/src/Tools/elftrans/elftrans.c and https://github.com/PureDarwin/PureDarwin/blob/4edd63a20f65ca941233ee7cd4da01fe5e4f0953/src/Tools/elftrans/stage_glibc.py for the pinned upstream loader and dynamic staging design.
