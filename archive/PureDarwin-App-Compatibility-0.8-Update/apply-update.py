#!/usr/bin/env python3
"""Apply a pinned PureDarwin compatibility update to a new regular disk image."""
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import struct
import subprocess
import tempfile

BASE_SHA256 = "e7d2e10d9951f189756c5dc68769d82153272f8d3d780027d9bd447c9a0da006"
GEOMETRY = (68157440, 6442450944)
CHUNK = 1 << 20

def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()

def sha(data):
    return hashlib.sha256(data).hexdigest()

def exact_transfer(source, dest, remaining, *, overwrite):
    """Sparse copy. A replacement range explicitly clears old nonzero blocks."""
    zero = bytes(CHUNK)
    while remaining:
        size = min(remaining, CHUNK)
        data = source.read(size)
        if len(data) != size:
            raise ValueError("truncated raw disk image")
        if data == zero[:size]:
            if overwrite and dest.read(size) != data:
                dest.seek(-size, os.SEEK_CUR)
                dest.write(data)
            elif not overwrite:
                dest.seek(size, os.SEEK_CUR)
        else:
            dest.write(data)
        remaining -= size

def raw_geometry(f):
    f.seek(512)
    h = f.read(512)
    if h[:8] != b"EFI PART":
        raise ValueError("base disk must be a raw, pinned GPT image")
    table_lba, total, entry_size = struct.unpack_from("<QII", h, 72)
    if not (table_lba == 2 and total >= 2 and entry_size == 128):
        raise ValueError("unexpected GPT layout")
    f.seek(table_lba * 512 + entry_size)
    e = f.read(entry_size)
    first, last = struct.unpack_from("<QQ", e, 32)
    g = first * 512, (last - first + 1) * 512
    if g != GEOMETRY:
        raise ValueError("unexpected root partition geometry")
    return g

def dquote(path):
    v = str(path)
    if any(ord(c) in (34, 92, 13, 10) for c in v):
        raise ValueError("unsupported temporary path")
    return '"' + v + '"'

def invoke(exe, image, cmd, *, write=False):
    opts = ["-w"] if write else []
    p = subprocess.run([exe, *opts, "-R", cmd, str(image)],
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                       text=True, check=True, timeout=35)
    return p.stdout

def fsstat(exe, image, target):
    return invoke(exe, image, "stat "+target)

def fetch(exe, image, target, local):
    local.unlink(missing_ok=True)
    invoke(exe, image, f"dump {target} {dquote(local)}")
    if not local.is_file():
        raise ValueError(f"could not extract {target}")
    return local.read_bytes()

def safe_guest_path(v):
    if not isinstance(v, str) or not re.fullmatch(r"/[A-Za-z0-9_./-]+", v):
        raise ValueError("unsupported guest pathname")
    if v != str(PurePosixPath(v)) or ".." in PurePosixPath(v).parts:
        raise ValueError("noncanonical guest pathname")
    if v != "/pd/ur" and not v.startswith(("/System/Library/Frameworks/", "/System/Library/PrivateFrameworks/", "/usr/lib/")):
        raise ValueError("guest path outside supported runtime")
    return v

def fill_from_manifest(exe, root, package, work):
    manifest = json.loads((package/"manifest.json").read_text())
    if manifest.get("base_sha256") != BASE_SHA256 or manifest.get("format") != 1:
        raise ValueError("incompatible update manifest")
    items = manifest.get("files", [])
    if not 0 < len(items) <= 64:
        raise ValueError("invalid manifest item count")
    written = set()
    staged = []
    for i, item in enumerate(items):
        dest = safe_guest_path(item["target"])
        if dest == "/" or dest in written:
            raise ValueError("duplicate target")
        written.add(dest)
        mode = fsstat(exe, root, dest)
        if item["previous"] is not None:
            if "Type: regular" not in mode:
                raise ValueError(f"expected regular file {dest}")
            if sha(fetch(exe, root, dest, work/"old")) != item["previous"]:
                raise ValueError(f"unexpected existing file {dest}")
        elif "Inode:" in mode:
            raise ValueError(f"added path already exists: {dest}")
        if "source" in item:
            source = safe_guest_path(item["source"])
            data = bytearray(fetch(exe, root, source, work/"old"))
            if sha(data) != item["source_sha256"]:
                raise ValueError(f"stock file hash mismatch for {source}")
            last = 0
            for off, patch in item["edits"]:
                chunk = bytes.fromhex(patch)
                if not chunk or off < last or off + len(chunk) > len(data):
                    raise ValueError("invalid stock byte edit")
                data[off:off+len(chunk)] = chunk
                last = off+len(chunk)
        else:
            data = (package/"payload"/f"{i:02}.bin").read_bytes()
        if sha(data) != item["sha256"]:
            raise ValueError(f"payload checksum mismatch for {dest}")
        staged.append((dest, item["previous"] is not None, data))

    # A relocated library can also be the source of another replacement.
    # Resolve every source against the original partition before writing.
    for dest, replace, data in staged:
        parents = list(PurePosixPath(dest).parents)[:-1]
        for d in reversed(parents):
            state = fsstat(exe, root, str(d))
            if "Inode:" not in state:
                invoke(exe, root, f"mkdir {d}", write=True)
                state = fsstat(exe, root, str(d))
            if "Type: directory" not in state:
                raise ValueError(f"parent is not a directory: {d}")
        p = work/"new"
        p.write_bytes(data)
        if replace:
            invoke(exe, root, f"rm {dest}", write=True)
        invoke(exe, root, f"write {dquote(p)} {dest}", write=True)
        invoke(exe, root, f"set_inode_field {dest} mode 0100755", write=True)
        if fetch(exe, root, dest, work/"check") != data or not re.search(r"Mode:\s+0755",fsstat(exe,root,dest)):
            raise ValueError(f"installed verification failed: {dest}")
        print(f"verified {dest}", flush=True)

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("base",type=Path)
    p.add_argument("output",type=Path)
    p.add_argument("--debugfs",default="debugfs")
    a = p.parse_args()
    package = Path(__file__).resolve().parent
    # Reject devices and symlinks, and never open existing output for write.
    if not stat.S_ISREG(a.base.lstat().st_mode):
        p.error("source must be a regular, uncompressed disk image")
    if a.output.exists() or a.output.is_symlink():
        p.error("output must be a new image filename")
    if not shutil.which(a.debugfs):
        p.error("debugfs is required (e2fsprogs)")
    with tempfile.TemporaryDirectory(prefix="pd-update-") as d:
        work = Path(d)
        root = work/"root.ext4"
        # Open a read-only snapshot handle; fail if its fixed content is not the tested base.
        with os.fdopen(os.open(a.base,os.O_RDONLY|os.O_NOFOLLOW),"rb") as source:
            if not stat.S_ISREG(os.fstat(source.fileno()).st_mode):
                p.error("source changed and is no longer a regular image")
            if hashlib.file_digest(source,"sha256").hexdigest() != BASE_SHA256:
                p.error("base SHA-256 mismatch; do not use this updater on another image")
            offset,length = raw_geometry(source)
            source.seek(offset)
            with root.open("wb") as f:
                exact_transfer(source,f,length,overwrite=False)
                f.truncate(length)
            fill_from_manifest(a.debugfs,root,package,work)
            # Generate the output in the destination directory, then publish without overwrite.
            with tempfile.NamedTemporaryFile(dir=a.output.parent, prefix=".pd-image-",delete=False) as pending:
                path = Path(pending.name)
                try:
                    source.seek(0)
                    exact_transfer(source,pending,os.fstat(source.fileno()).st_size,overwrite=False)
                    pending.truncate(os.fstat(source.fileno()).st_size)
                    source.seek(0)
                    if hashlib.file_digest(source,"sha256").hexdigest() != BASE_SHA256:
                        raise ValueError("source changed during staging")
                    pending.seek(offset)
                    with root.open("rb") as f:
                        exact_transfer(f,pending,length,overwrite=True)
                    pending.flush()
                    os.fsync(pending.fileno())
                    os.link(path,a.output)
                finally:
                    path.unlink(missing_ok=True)
    print(f"Created compatibility test image: {a.output}")

if __name__ == "__main__":
    main()
