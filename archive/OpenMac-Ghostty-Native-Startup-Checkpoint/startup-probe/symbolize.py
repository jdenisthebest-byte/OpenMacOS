#!/usr/bin/env python3
"""Symbolize the bounded guest startup sample against the exact boot image."""
import bisect, functools, hashlib, os, re, runpy, subprocess, sys
from pathlib import Path
if len(sys.argv)<4: raise SystemExit('usage: symbolize.py SERIAL_LOG ROOT_EXT4 CACHE [thread]')
lab=Path(__file__).resolve().parents[2]
MachO=runpy.run_path(str(lab/'audit-swiftui.py'))['MachO']
log,root,cache=map(Path,sys.argv[1:4])
only=int(sys.argv[4]) if len(sys.argv)>4 else 0
cache.mkdir(parents=True,exist_ok=True)
debugfs=lab/'bins/usr/sbin/debugfs'
env=os.environ|{'LD_LIBRARY_PATH':str(lab/'bins/usr/lib/x86_64-linux-gnu')}
@functools.lru_cache(None)
def image(path):
    if not path.startswith('/') or any(c in path for c in ('"', '\n', '\r')) or '..' in Path(path).parts:return None
    if path=='/Applications/Ghostty.app/Contents/MacOS/ghostty':
        local=lab/'ghostty-readback'
    else:
        local=(cache/(hashlib.sha256(path.encode()).hexdigest()[:16]+'-'+Path(path).name)).resolve()
        if not local.is_file():
            subprocess.run([str(debugfs),'-R',f'dump "{path}" "{local}"',str(root.resolve())],env=env,capture_output=True)
    if not local.is_file():return None
    a=MachO(local)
    text=next((a.unpack('<QQ',at+24) for k,at,_ in a.commands if k==0x19 and a.take(at+8,16).rstrip(b'\0')==b'__TEXT'),None)
    if not text:return None
    symbols={}
    for k,at,_ in a.commands:
        if k!=2:continue
        sym,n,strings,end=a.unpack('<4I',at+8)
        for i in range(n):
            name,ty,sec,_,addr=a.unpack('<IBBHQ',sym+16*i)
            if (ty&0xee)==0xe and sec and name and text[0]<=addr<text[0]+text[1]:
                value=a.string(strings+name,strings+end)[0]
                if not value.startswith(('ltmp','Ltmp')): symbols.setdefault(addr,value)
    addrs=sorted(symbols)
    return text,addrs,symbols
images=[]; frames=[]; samples=[]
for line in log.read_text(errors='replace').splitlines():
    if m:=re.search(r'PD_SAMPLE_AT=(\d+)',line):
        if frames:samples.append((stamp,images,frames))
        stamp=m[1]; images=[]; frames=[]
    if m:=re.search(r'PD_IMAGE base=([a-f0-9]+) path=(\S.+)',line):images.append((int(m[1],16),m[2]))
    if m:=re.search(r'PD_THREAD index=(\d+) rip=([a-f0-9]+)',line):
        if int(m[1])==only:frames.append(('rip',int(m[2],16)))
    if m:=re.search(r'PD_FRAME index=(\d+) frame=(\d+) pc=([a-f0-9]+)',line):
        if int(m[1])==only:frames.append((m[2],int(m[3],16)))
if frames:samples.append((stamp,images,frames))
for stamp,images,frames in samples:
    print(f'Sample {stamp}s, thread {only}')
    for index,pc in frames:
        for base,path in sorted(images,reverse=True):
            if not 0<=pc-base<=128*1024*1024:continue
            try: data=image(path)
            except (OSError, ValueError, UnicodeError):continue
            if not data:continue
            (vm,size),addrs,syms=data
            if pc-base>=size:continue
            addr=pc-base+vm
            at=bisect.bisect_right(addrs,addr)-1
            suffix=f'{syms[addrs[at]]}+0x{addr-addrs[at]:x}' if at>=0 else ''
            print(f'  {index}  {pc:#x}  {Path(path).name}+0x{pc-base:x}  {suffix}')
            break
        else:print(f'  {index}  {pc:#x}  unknown')
