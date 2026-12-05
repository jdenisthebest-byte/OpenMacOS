#!/usr/bin/env python3
"""Apply an OpenMac runtime overlay or stage a disposable test image."""

import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import plistlib
import re
import stat
import subprocess
import tempfile

MIB = 1024 * 1024
ROOT_START = 65 * MIB
ROOT_SIZE = 6144 * MIB
GUEST_DIRECTORY = "/opt/openmac-compat"
DAEMON = "/Library/LaunchDaemons/org.openmac.compatibility-probe.plist"
SYSTEM_TOOLS = {"/usr/bin/login", "/usr/bin/ping", "/usr/sbin/arp", "/usr/sbin/ifconfig", "/usr/sbin/netstat", "/usr/sbin/route"}


def sparse_transfer(source, destination, length):
    for remaining in range(length, 0, -MIB):
        count = min(MIB, remaining)
        block = source.read(count)
        if len(block) != count:
            raise EOFError("truncated disk image")
        if block.count(b"\x00") == count:
            destination.seek(count, 1)
        else:
            destination.write(block)


def debugfs(executable, image, command, write=False):
    args = [executable, *(["-w"] if write else []), "-R", command, str(image)]
    return subprocess.run(args, check=True, text=True, capture_output=True).stdout


def quote(path):
    value = str(path)
    if any(character in value for character in ('"', "\\", "\n", "\r")):
        raise ValueError("unsupported temporary pathname")
    return f'"{value}"'


def install_file(executable, partition, scratch, host, guest, mode, previous=None):
    for parent in reversed(PurePosixPath(guest).parents):
        state = debugfs(executable, partition, f"stat {parent}")
        if "Inode:" not in state:
            debugfs(executable, partition, f"mkdir {parent}", True)
            state = debugfs(executable, partition, f"stat {parent}")
        if "Type: directory" not in state:
            raise ValueError(f"expected a directory at {parent}")
    state = debugfs(executable, partition, f"stat {guest}")
    check = scratch / "check"
    check.unlink(missing_ok=True)
    if previous is not None:
        if "Type: regular" not in state:
            raise ValueError(f"expected a regular file to replace at {guest}")
        debugfs(executable, partition, f"dump {guest} {quote(check)}")
        if not check.is_file() or hashlib.sha256(check.read_bytes()).hexdigest() != previous:
            raise ValueError(f"unexpected original file at {guest}")
        check.unlink()
        debugfs(executable, partition, f"rm {guest}", True)
    elif "Inode:" in state:
        raise ValueError(f"destination already exists: {guest}")
    debugfs(executable, partition, f"write {quote(host.resolve())} {guest}", True)
    debugfs(executable, partition, f"set_inode_field {guest} mode 0{(stat.S_IFREG | mode):o}", True)
    debugfs(executable, partition, f"dump {guest} {quote(check)}")
    state = debugfs(executable, partition, f"stat {guest}")
    if not check.is_file() or check.read_bytes() != host.read_bytes() or f"Mode:  0{mode:o}" not in state:
        raise ValueError(f"failed to stage {guest}")


def install_runtime(executable, partition, scratch, runtime):
    manifest = json.loads((runtime / "manifest.json").read_text())
    if manifest.get("format") != 1:
        raise ValueError("unsupported runtime manifest format")
    files = manifest["files"]
    if not 0 < len(files) <= 32:
        raise ValueError("unexpected runtime manifest size")
    seen = set()
    for entry in files:
        guest, name = entry["target"], entry["file"]
        if (not (guest.startswith(("/usr/lib/", "/System/Library/Frameworks/")) or guest in SYSTEM_TOOLS) or
                not re.fullmatch(r"/[A-Za-z0-9_./-]+", guest) or
                ".." in PurePosixPath(guest).parts or str(PurePosixPath(guest)) != guest or
                guest in seen or not re.fullmatch(r"[A-Za-z0-9_.-]+", name) or name in (".", "..")):
            raise ValueError(f"invalid runtime manifest entry: {guest}")
        seen.add(guest)
        host = runtime / "payload" / name
        if not stat.S_ISREG(host.lstat().st_mode) or hashlib.sha256(host.read_bytes()).hexdigest() != entry["sha256"]:
            raise ValueError(f"runtime payload checksum mismatch: {name}")
        install_file(executable, partition, scratch, host, guest, 0o755, entry.get("previous"))


def provision(base, output, debugfs_path, runtime=None, probe=True):
    boot_size = base.stat().st_size
    with tempfile.TemporaryDirectory(prefix="openmac-stage-") as directory:
        scratch = Path(directory)
        partition = scratch / "root.ext4"
        with base.open("rb") as source, partition.open("wb") as root:
            source.seek(512)
            if source.read(8) != b"EFI PART" or boot_size < ROOT_START + ROOT_SIZE:
                raise ValueError("expected the OpenMac GPT disk geometry")
            source.seek(ROOT_START + 1080)
            if source.read(2) != b"\x53\xef":
                raise ValueError("expected the OpenMac ext4 root partition")
            source.seek(ROOT_START)
            sparse_transfer(source, root, ROOT_SIZE)
            root.truncate(ROOT_SIZE)

        if runtime is not None:
            install_runtime(debugfs_path, partition, scratch, runtime)
        if probe:
            guest_script = GUEST_DIRECTORY + "/guest-probe.sh"
            daemon = scratch / "probe.plist"
            daemon.write_bytes(plistlib.dumps({
                "Label": "org.openmac.compatibility-probe",
                "ProgramArguments": ["/bin/bash", guest_script],
                "RunAtLoad": True,
                "StandardOutPath": "/dev/console",
                "StandardErrorPath": "/dev/console",
            }))
            script = Path(__file__).with_name("guest-probe.sh")
            install_file(debugfs_path, partition, scratch, daemon, DAEMON, 0o644)
            install_file(debugfs_path, partition, scratch, script, guest_script, 0o644)

        with base.open("rb") as source, partition.open("rb") as root, output.open("xb") as target:
            sparse_transfer(source, target, ROOT_START)
            sparse_transfer(root, target, ROOT_SIZE)
            source.seek(ROOT_START + ROOT_SIZE)
            sparse_transfer(source, target, boot_size - ROOT_START - ROOT_SIZE)
            target.truncate(boot_size)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--fixtures", type=Path, help="stage a dedicated test image with this fixture directory")
    parser.add_argument("--debugfs", default="debugfs")
    parser.add_argument("--mke2fs", default="mke2fs")
    parser.add_argument("--runtime", type=Path, help="install a checksum-verified runtime overlay")
    args = parser.parse_args()
    if not stat.S_ISREG(args.base.lstat().st_mode) or args.output.exists() or args.output.is_symlink():
        parser.error("expected a regular boot image and a new output path")
    if args.fixtures is None:
        if args.runtime is None:
            parser.error("expected a runtime overlay or a fixture directory")
        provision(args.base, args.output, args.debugfs, args.runtime, probe=False)
        print(args.output.resolve())
        return
    if not args.fixtures.is_dir():
        parser.error("expected a fixture directory")
    args.output.mkdir(parents=True, exist_ok=False)
    data = args.output / "fixtures.ext4"
    total = sum(path.stat().st_size for path in args.fixtures.rglob("*")
                if not path.is_symlink() and path.is_file())
    with data.open("xb") as file:
        file.truncate(((total + 320 * MIB + MIB - 1) // MIB) * MIB)
    subprocess.run([args.mke2fs, "-F", "-q", "-t", "ext4", "-b", "4096", "-m", "0", "-O", "^orphan_file",
                    "-L", "OpenMacLab", "-d", str(args.fixtures), str(data)], check=True)
    provision(args.base, args.output / "boot.img", args.debugfs, args.runtime)
    print(args.output.resolve())


if __name__ == "__main__":
    main()
