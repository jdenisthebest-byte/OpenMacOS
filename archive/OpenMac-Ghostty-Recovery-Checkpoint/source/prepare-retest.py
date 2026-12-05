import os, plistlib, shlex, stat, subprocess, hashlib
from pathlib import Path
os.environ["LD_LIBRARY_PATH"] = str(Path("bins/usr/lib/x86_64-linux-gnu").resolve())
d = str(Path("bins/usr/sbin/debugfs").resolve())
root = "retest.ext4"
app = Path("extract/Ghostty.app")
expected = "4b30ac9b049cdf9eb75b6d8c7764856c2b882de97c688dce8a1b80916b55271b"
def digest(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()
assert digest(app/"Contents/MacOS/ghostty") == expected
def quote(s):
    assert not any(c in str(s) for c in ('"', '\n', '\\'))
    return '"'+str(s)+'"'
dest = Path("/Applications/Ghostty.app")
commands = []
entries = [app, *sorted(app.rglob("*"), key=lambda p: (len(p.parts), p))]
for p in entries:
    out = dest / p.relative_to(app)
    if p.is_symlink():
        link = os.readlink(p)
        assert not link.startswith("/") and ".." not in Path(link).parts
        commands += [f"symlink {quote(out)} {quote(link)}"]
    elif p.is_dir():
        commands += [f"mkdir {quote(out)}"]
    else:
        mode = stat.S_IMODE(p.stat().st_mode)
        commands += [f"write {quote(p.resolve())} {quote(out)}", f"set_inode_field {quote(out)} mode {0o100000|mode:#o}".replace("0o", "0")]
probe = Path("ghostty-retest.sh").resolve()
probe.write_text("""#!/bin/bash
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
export HOME=/var/root XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0
for ((i=0; i<100; ++i)); do
    [[ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]] && break
    sleep 1
done
[[ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]] || { echo PD_GHOSTTY_DESKTOP_NOT_READY; exit 90; }
echo PD_GHOSTTY_STOCK_LAUNCH
/Applications/Ghostty.app/Contents/MacOS/ghostty &
pid=$!
for ((i=0; i<90; ++i)); do
    kill -0 "$pid" 2>/dev/null || break
    sleep 1
done
if kill -0 "$pid" 2>/dev/null; then
    echo PD_GHOSTTY_PROCESS_ALIVE_90S
    kill -TERM "$pid"
fi
wait "$pid"
echo "PD_GHOSTTY_STOCK_EXIT=$?"
""")
conf = Path("org.puredarwin.ghostty-retest.plist").resolve()
conf.write_bytes(plistlib.dumps(dict(Label="org.puredarwin.ghostty-retest",ProgramArguments=["/bin/bash","/pd/ghostty-retest.sh"],RunAtLoad=True,StandardOutPath="/dev/console",StandardErrorPath="/dev/console")))
commands += [f"write {quote(probe)} /pd/ghostty-retest.sh",f"write {quote(conf)} /System/Library/LaunchDaemons/{conf.name}"]
Path("retest.debugfs.cmds").write_text("\n".join(commands)+"\n")
with open("retest-stage.log","w") as log:
    subprocess.run([d,"-w","-f","retest.debugfs.cmds",root],stdout=log,stderr=log,check=True)
with open("retest-stage.log") as log:
    errors=[line for line in log if any(x in line for x in ("File not found","Could not allocate","Usage:","Ext2 inode is not a directory","Invalid argument","already exists"))]
assert not errors, errors[:10]
subprocess.run([d,"-R",f"dump {dest}/Contents/MacOS/ghostty ghostty-readback",root],check=True)
assert digest(Path("ghostty-readback")) == expected
print("Ghostty executable readback verified")
