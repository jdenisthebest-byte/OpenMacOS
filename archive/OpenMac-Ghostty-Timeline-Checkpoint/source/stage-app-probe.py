#!/usr/bin/env python3
"""Stage one verified public bundle in a NEW local disposable test-root copy.

Never run against the only copy of a guest image or a block device. This does
not start the app and is not evidence that any app works.
"""
import hashlib
import json
import os
import plistlib
import stat
import subprocess
import sys
from pathlib import Path

here = Path(__file__).resolve().parent
os.chdir(here.parent)
if len(sys.argv) != 3:
    raise SystemExit("usage: stage-app-probe.py EXACT_BUNDLE_NAME DISPOSABLE.ext4")
bundle_name, root = sys.argv[1], Path(sys.argv[2]).resolve()
if root.parent != here or not root.name.startswith("probe-") or root.suffix != ".ext4":
    raise SystemExit("root must be an isolated catch-up/probe-*.ext4 copy")
if not root.is_file() or not stat.S_ISREG(root.stat().st_mode):
    raise SystemExit("regular copied test partition required")
manifest = json.loads((here/"app-inputs/manifest.json").read_text())
row, = [r for r in manifest if r["bundle"] == bundle_name and r["x86_64"] is True]
app = (here / "app-inputs" / row["relative_path"]).resolve(strict=True)
assert app.is_relative_to(here / "app-inputs" / "bundles")
exe = app / "Contents" / "MacOS" / row["executable"]
def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f,"sha256").hexdigest()
if digest(exe) != row["sha256"]:
    raise SystemExit("intended app hash mismatch")
dest=Path("/Applications") / app.name
def q(s):
    s=str(s)
    if any(c in s for c in ('\n','\r','"','\\')):
        raise ValueError("unrepresentable guest path")
    return '"'+s+'"'
env = os.environ | {"LD_LIBRARY_PATH": str(Path("bins/usr/lib/x86_64-linux-gnu").resolve())}
dbg = str(Path("bins/usr/sbin/debugfs").resolve())
def invoke(args):
    return subprocess.run([dbg,*args,str(root)],env=env,text=True,capture_output=True,check=True)
if "Inode:" in invoke(["-R",f"stat {q(dest)}"]).stdout:
    raise SystemExit("app already staged")
commands=[]
for p in [app,*sorted(app.rglob("*"), key=lambda p:(len(p.parts),p))]:
    target=dest/p.relative_to(app)
    if p.is_symlink():
        link=os.readlink(p)
        if not (p.parent/link).resolve().is_relative_to(app):
            raise ValueError(f"app symlink escapes bundle: {p}")
        commands.append(f"symlink {q(target)} {q(link)}")
    elif p.is_dir():
        commands.append(f"mkdir {q(target)}")
    elif p.is_file():
        mode=0o100000 | (p.stat().st_mode & 0o777)
        commands += [f"write {q(p)} {q(target)}",f"set_inode_field {q(target)} mode 0{mode:o}"]
    else:
        raise ValueError(f"unexpected special file: {p}")
log=root.with_suffix(".debugfs")
log.write_text("\n".join(commands)+"\n")
result=invoke(["-w","-f",str(log)])
root.with_suffix(".stage.log").write_text(result.stdout+result.stderr)
if any(x in result.stderr for x in ("File not found","Usage:","Invalid argument","Could not allocate","already exists")):
    raise SystemExit("staging failed; inspect its diagnostic output; discard test copy")
readback=root.with_suffix(".readback")
readback.unlink(missing_ok=True)
invoke(["-R",f"dump {q(dest/exe.relative_to(app))} {q(readback)}"])
if not readback.is_file() or digest(readback)!=row["sha256"]:
    raise SystemExit("guest executable readback hash mismatch")
print(json.dumps({"installed":str(dest),"binary_sha256":row["sha256"],"x86_64":True}))
