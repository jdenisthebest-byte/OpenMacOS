#!/usr/bin/env python3
"""FMG v1 reference implementation. Immutable image, not a kernel mount."""
import argparse
import binascii
import os
import pathlib
import shutil
import stat
import struct
import sys
import tempfile
from collections import deque
from dataclasses import dataclass

MAGIC=b'FMGFS1\0\0'
HEADER=struct.Struct('<8sIIQQ')
RECORD=struct.Struct('<B3xIIQQI')
MAX_INDEX=32*1024*1024
MAX_COUNT=100000
MAX_PATH=4096
CHUNK=1024*1024
DIR,FILE,LINK=1,2,3

@dataclass(frozen=True)
class Entry:
    kind:int
    mode:int
    path:str
    offset:int
    length:int
    crc:int

def validate_path(p):
    if not p or len(p.encode('utf-8'))>MAX_PATH or '\\' in p or any(ord(c)<32 or ord(c)==127 for c in p) or any(x in ('','.','..') for x in p.split('/')):
        raise ValueError('invalid relative path: '+repr(p))

def validate_tree(entries, links):
    table={e.path:e for e in entries}
    if len(table)!=len(entries): raise ValueError('duplicate path')
    for e in entries:
        validate_path(e.path)
        parent=e.path.rpartition('/')[0]
        if parent and (parent not in table or table[parent].kind!=DIR):
            raise ValueError('missing or non-directory parent: '+e.path)
    for path, target in links.items():
        if not target or target.startswith('/') or '\\' in target or len(target.encode())>MAX_PATH or any(ord(c)<32 or ord(c)==127 for c in target):
            raise ValueError('unsafe link: '+path)
        cur=path.split('/')[:-1]; todo=deque(target.split('/')); hops=0
        while todo:
            part=todo.popleft()
            if part in ('','.'): continue
            if part=='..':
                if not cur: raise ValueError('link escapes image: '+path)
                cur.pop(); continue
            cur.append(part); name='/'.join(cur)
            e=table.get(name)
            if e is None: raise ValueError('dangling link: '+path)
            if e.kind==LINK:
                hops+=1
                if hops>40: raise ValueError('link loop: '+path)
                cur.pop(); todo.extendleft(reversed(links[name].split('/')))
            elif todo and e.kind!=DIR: raise ValueError('non-directory in link: '+path)

def read_exact(f,n):
    b=f.read(n)
    if len(b)!=n: raise ValueError('truncated image')
    return b

class Image:
    def __init__(self,path):
        self.path=pathlib.Path(path)
        self.f=self.path.open('rb')
        try:
            magic,n,res,ix,payload=HEADER.unpack(read_exact(self.f,HEADER.size))
            if magic!=MAGIC or res or n>MAX_COUNT or ix>MAX_INDEX or HEADER.size+ix+payload!=os.fstat(self.f.fileno()).st_size:
                raise ValueError('invalid FMG header')
            buf=read_exact(self.f,ix); pos=0; end=0; last=b''; self.entries=[]; self.base=HEADER.size+ix
            for _ in range(n):
                if pos+RECORD.size>len(buf): raise ValueError('truncated index')
                if buf[pos+1:pos+4]!=b'\0'*3: raise ValueError('reserved flags')
                kind,mode,plen,offset,length,crc=RECORD.unpack_from(buf,pos); pos+=RECORD.size
                if plen<1 or plen>MAX_PATH or pos+plen>len(buf): raise ValueError('bad path length')
                raw=buf[pos:pos+plen]; pos+=plen
                if raw<=last or kind not in (DIR,FILE,LINK) or mode&~0o777 or offset!=end or length>payload-end or (kind==DIR and (length or crc)) or (kind==LINK and (length<1 or length>MAX_PATH)):
                    raise ValueError('invalid index record')
                last=raw; end+=length
                self.entries.append(Entry(kind,mode,raw.decode('utf-8'),offset,length,crc))
            if pos!=len(buf) or end!=payload: raise ValueError('inconsistent index size')
            self.by_path={e.path:e for e in self.entries}
            if sum(e.length for e in self.entries if e.kind==LINK)>8*1024*1024: raise ValueError('link data too large')
            self.links={e.path:self.read(e).decode('utf-8') for e in self.entries if e.kind==LINK}
            validate_tree(self.entries,self.links)
        except BaseException:
            self.f.close(); raise
    def close(self): self.f.close()
    def __enter__(self): return self
    def __exit__(self,*args): self.close()
    def stream(self,e,out=None,buffer=None,sequential=False):
        if not sequential: self.f.seek(self.base+e.offset)
        left=e.length; crc=0
        if left:
            buffer=buffer if buffer is not None else bytearray(min(left,CHUNK))
            view=memoryview(buffer)
        while left:
            n=self.f.readinto(view[:min(left,len(view))])
            if not n: raise ValueError('truncated image')
            b=view[:n]; crc=binascii.crc32(b,crc); left-=n
            if out is not None: out.write(b)
        if crc!=e.crc: raise ValueError('CRC mismatch: '+e.path)
    def read(self,e):
        import io
        out=io.BytesIO(); self.stream(e,out); return out.getvalue()
    def verify(self):
        self.f.seek(self.base); buffer=bytearray(CHUNK)
        for e in self.entries: self.stream(e,buffer=buffer,sequential=True)
    def audit(self,root):
        """Compare extracted tree byte-for-byte with this image; no execution."""
        root=pathlib.Path(root)
        if not root.is_dir() or root.is_symlink(): raise ValueError('expected real audit directory')
        seen=set()
        for directory,dirs,files in os.walk(root,followlinks=False):
            for name in dirs+files: seen.add((pathlib.Path(directory)/name).relative_to(root).as_posix())
        if seen!=set(self.by_path): raise ValueError('installed tree contains missing or unexpected entries')
        for e in self.entries:
            p=root/e.path; mode=p.lstat().st_mode
            if e.kind==DIR:
                if not stat.S_ISDIR(mode) or stat.S_IMODE(mode)!=(e.mode&0o755|0o500): raise ValueError('directory mismatch: '+e.path)
            elif e.kind==LINK:
                if not stat.S_ISLNK(mode) or os.readlink(p)!=self.links[e.path]: raise ValueError('link mismatch: '+e.path)
            else:
                if not stat.S_ISREG(mode) or stat.S_IMODE(mode)!=(e.mode&0o755|0o400) or p.stat().st_size!=e.length: raise ValueError('file mismatch: '+e.path)
                self.f.seek(self.base+e.offset); left=e.length; crc=0
                with os.fdopen(os.open(p,os.O_RDONLY|os.O_NOFOLLOW),'rb') as inp:
                    while left:
                        data=read_exact(self.f,min(CHUNK,left)); left-=len(data); crc=binascii.crc32(data,crc)
                        if data!=read_exact(inp,len(data)): raise ValueError('content mismatch: '+e.path)
                    if inp.read(1): raise ValueError('file changed: '+e.path)
                if crc!=e.crc: raise ValueError('CRC mismatch: '+e.path)
    def unpack(self,dest):
        dest=pathlib.Path(dest)
        # Publish only after all contents are verified. Destination must not exist.
        if os.path.lexists(dest): raise FileExistsError(dest)
        dest.parent.mkdir(parents=True,exist_ok=True)
        tmp=pathlib.Path(tempfile.mkdtemp(prefix='.fmg-',dir=dest.parent))
        try:
            buffer=bytearray(CHUNK)
            for e in self.entries:
                p=tmp/e.path
                if e.kind==DIR: p.mkdir(mode=0o700)
                elif e.kind==FILE:
                    with p.open('xb') as out: self.stream(e,out,buffer=buffer)
                    p.chmod(e.mode & 0o755 | 0o400)
            for e in self.entries:
                if e.kind==LINK: (tmp/e.path).symlink_to(self.links[e.path])
            for e in reversed(self.entries):
                if e.kind==DIR: (tmp/e.path).chmod(e.mode & 0o755 | 0o500)
            if os.path.lexists(dest): raise FileExistsError(dest)
            os.rename(tmp,dest)
        finally:
            if tmp.exists():
                for e in self.entries:
                    if e.kind==DIR and (tmp/e.path).is_dir(): (tmp/e.path).chmod(0o700)
                shutil.rmtree(tmp)

def pack(source,dest):
    source=pathlib.Path(source).resolve(strict=True); dest=pathlib.Path(dest).absolute()
    if not source.is_dir(): raise ValueError('source must be a directory')
    if source==dest.resolve() or source in dest.resolve().parents: raise ValueError('output inside source')
    if os.path.lexists(dest): raise FileExistsError(dest)
    paths=[]
    def walk(directory):
        for p in directory.iterdir():
            rel=p.relative_to(source).as_posix(); validate_path(rel); s=p.lstat(); paths.append((rel,p,s))
            if len(paths)>MAX_COUNT: raise ValueError('too many entries')
            if stat.S_ISDIR(s.st_mode): walk(p)
    walk(source); paths.sort(key=lambda r:r[0].encode()); ix=sum(RECORD.size+len(x[0].encode()) for x in paths)
    if ix>MAX_INDEX: raise ValueError('index too large')
    dest.parent.mkdir(parents=True,exist_ok=True)
    fd,tmp=tempfile.mkstemp(prefix='.fmg-',dir=dest.parent); entries=[]; links={}; offset=0
    try:
        with os.fdopen(fd,'w+b') as out:
            out.seek(HEADER.size+ix)
            for name,p,s in paths:
                mode=stat.S_IMODE(s.st_mode)&0o777; crc=length=0
                if stat.S_ISDIR(s.st_mode): kind=DIR
                elif stat.S_ISREG(s.st_mode):
                    kind=FILE
                    with os.fdopen(os.open(p,os.O_RDONLY|os.O_NOFOLLOW),'rb') as inp:
                        if not stat.S_ISREG(os.fstat(inp.fileno()).st_mode): raise ValueError('source changed')
                        while True:
                            b=inp.read(CHUNK)
                            if not b: break
                            out.write(b); crc=binascii.crc32(b,crc); length+=len(b)
                    if length!=s.st_size: raise ValueError('source changed: '+name)
                elif stat.S_ISLNK(s.st_mode):
                    kind=LINK; target=os.readlink(p); b=target.encode(); length=len(b); crc=binascii.crc32(b); out.write(b); links[name]=target
                else: raise ValueError('special file: '+name)
                entries.append(Entry(kind,mode,name,offset,length,crc)); offset+=length
            if sum(e.length for e in entries if e.kind==LINK)>8*1024*1024: raise ValueError('link data too large')
            validate_tree(entries,links)
            out.seek(0); out.write(HEADER.pack(MAGIC,len(entries),0,ix,offset))
            for e in entries:
                b=e.path.encode(); out.write(RECORD.pack(e.kind,e.mode,len(b),e.offset,e.length,e.crc)); out.write(b)
            out.flush(); os.fsync(out.fileno())
        # link provides atomic no-overwrite publication for same-filesystem temp file.
        os.link(tmp,dest)
    finally: os.unlink(tmp)

def main():
    p=argparse.ArgumentParser(description=__doc__); sub=p.add_subparsers(dest='op',required=True)
    q=sub.add_parser('pack'); q.add_argument('source'); q.add_argument('image')
    for op in ('list','verify','unpack','cat','audit'):
        q=sub.add_parser(op); q.add_argument('image')
        if op in ('unpack','audit'): q.add_argument('destination')
        if op=='cat': q.add_argument('path')
    a=p.parse_args()
    if a.op=='pack': pack(a.source,a.image); return
    with Image(a.image) as im:
        if a.op=='list':
            for e in im.entries: print(f'{e.kind}\t{e.length}\t{e.path}')
        elif a.op=='verify': im.verify(); print(f'FMG verified: {len(im.entries)} entries')
        elif a.op=='unpack': im.unpack(a.destination)
        elif a.op=='audit': im.audit(a.destination); print('FMG extracted tree verified')
        elif a.op=='cat':
            e=im.by_path[a.path]
            if e.kind!=FILE: raise ValueError('not a regular file')
            im.stream(e,sys.stdout.buffer)
if __name__=='__main__':
    try: main()
    except (ValueError,OSError,KeyError,UnicodeError) as e: print(f'fmg: {e}',file=sys.stderr); sys.exit(1)
