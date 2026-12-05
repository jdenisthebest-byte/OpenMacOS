import gzip, os, stat, shutil, glob
from pathlib import Path
root=Path('toolchain/darwin')
f=gzip.open(glob.glob('toolchain/macos-xar/*/Payload')[0],'rb')
count=0
while h:=f.read(76):
 assert h[:6]==b'070707',h[:18]
 n=int(h[59:65],8); size=int(h[65:76],8); mode=int(h[18:24],8)
 name=f.read(n)[:-1].decode()
 if name=='TRAILER!!!': break
 parts=Path(name).parts
 if parts[:3]==('usr','lib','swift') and '..' not in parts:
  p=root.joinpath(*parts[3:]); count+=1
  if stat.S_ISDIR(mode): p.mkdir(exist_ok=True,parents=True)
  elif stat.S_ISLNK(mode):
   p.parent.mkdir(parents=True,exist_ok=True)
   target=f.read(size).decode(); size=0
   if not p.is_symlink() and not p.exists(): p.symlink_to(target)
  elif stat.S_ISREG(mode):
   p.parent.mkdir(parents=True,exist_ok=True)
   with p.open('wb') as out:
    while size:
     data=f.read(min(size,1<<20)); assert data
     size-=len(data);out.write(data)
 while size:
  data=f.read(min(size,1<<22)); assert data
  size-=len(data)
print(count, 'compiler-resource entries')
