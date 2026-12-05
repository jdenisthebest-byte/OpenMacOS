#!/usr/bin/env python3
"""Audit the original Intel app's direct strong imports against guest provider export trees.
Report unavailable or unparsable providers separately; this is not launch proof.
"""
import hashlib,importlib.util,json,os,subprocess,sys
from pathlib import Path
if len(sys.argv)!=4:
    raise SystemExit("usage: audit-ghostty-providers.py APP_BINARY ROOT_EXT4 LIB_CACHE")
lab=Path(__file__).resolve().parent.parent
spec=importlib.util.spec_from_file_location("macho_audit",lab/"audit-swiftui.py")
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
app=m.MachO(sys.argv[1]);root=Path(sys.argv[2]).resolve();cache=Path(sys.argv[3]);cache.mkdir(parents=True,exist_ok=True)
dbg=lab/"bins/usr/sbin/debugfs"; env=os.environ|{"LD_LIBRARY_PATH":str(lab/"bins/usr/lib/x86_64-linux-gnu")}
paths=lambda a:[(cmd,a.string(at+a.unpack("<I",at+8)[0],at+size)[0])
                for cmd,at,size in a.commands if cmd in m.DYLIB_COMMANDS]
libs=[p for _,p in paths(app)]
cmd,=[at for k,at,_ in app.commands if k==0x80000034];base,size=app.unpack("<II",cmd+8)
v,_,start,strings,n,f,s=app.unpack("<7I",base);step={1:4,2:8,3:16}.get(f)
if v or s or not step or start+n*step>size or strings>=size:raise SystemExit("unsupported import table")
provider_cache={}
app_executable="/Applications/Ghostty.app/Contents/MacOS/ghostty"
sparkle="@rpath/Sparkle.framework/Versions/B/Sparkle"
rpaths={app.string(at+app.unpack("<I",at+8)[0],at+size)[0] for cmd,at,size in app.commands if cmd==0x8000001c}
def exports(path,parents=frozenset()):
    if path==sparkle and "@executable_path/../Frameworks" in rpaths:
        path=str(Path(app_executable).parents[1]/"Frameworks"/path.removeprefix("@rpath/"))
    if not path.startswith("/") or '"' in path or "\n" in path or ".." in Path(path).parts:return None
    if path in provider_cache:return provider_cache[path]
    if path in parents:return set()
    local=cache/(hashlib.sha256(path.encode()).hexdigest()[:16]+"-"+Path(path).name)
    if not local.is_file():
        p=subprocess.run([str(dbg),"-R",f'dump "{path}" "{local.resolve()}"',str(root)],env=env,capture_output=True)
        if p.returncode or not local.is_file():return None
    try:
        a=m.MachO(local)
        maps=[a.unpack("<II",at+8)[1] if cmd==0x80000033 else a.unpack("<II",at+40)[1]
              for cmd,at,_ in a.commands if cmd in (0x80000033,0x22,0x80000022)]
        result=a.exports() if any(maps) else set()
        for cmd,dependency in paths(a):
            if cmd==0x8000001f:
                nested=exports(dependency,parents|{path})
                if nested is not None:result.update(nested)
        provider_cache[path]=result
        return result
    except (ValueError,OSError,UnicodeError):return None
rows={}
for i in range(n):
    at=base+start+i*step
    if f==3:
        val,name=app.unpack("<II",at);ordinal,weak=val&65535,val&(1<<16)
    else:
        val,=app.unpack("<I",at);ordinal,weak=val&255,val&(1<<8);name=val>>9
    if weak or not 1<=ordinal<=len(libs):continue
    path=libs[ordinal-1];sym,_=app.string(base+strings+name,base+size)
    rows.setdefault(path,[]).append(sym)
out={}
for path,entries in rows.items():
    found=exports(path);entries=list(dict.fromkeys(entries))
    out[path]={"requested":len(entries),"matched":None if found is None else sum(x in found for x in entries),
               "missing":None if found is None else [x for x in entries if x not in found]}
print(json.dumps(out,indent=2))
