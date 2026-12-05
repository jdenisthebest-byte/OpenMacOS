#!/usr/bin/env python3
"""FMG 2.0 beta: native extraction, verification and parallel range reads."""
import argparse, binascii, ctypes as C, ctypes.util, os, pathlib, shutil, stat, struct, sys, tempfile, io
from dataclasses import dataclass
from concurrent.futures import ThreadPoolExecutor
from collections import deque
from contextlib import contextmanager
import fmg_v1 as v1
from fmg_v1 import DIR, FILE, LINK, MAX_INDEX, MAX_COUNT, MAX_PATH, validate_tree, validate_path, read_exact
MAGIC=b'FMGFS2\0\0'
MAGIC3=b'FMGFS3\0\0'
CHUNK_OPTIONS=(4,8,16,32)
COMPACT_LEVEL=17
COMPACT_CHUNK_MIB=16
HEADER=struct.Struct('<8sIIQQ')
RECORD=struct.Struct('<B3xIIQQII') # kind, mode, path bytes, raw length, stored offset, CRC, block count
BLOCK=struct.Struct('<III') # raw length, stored length, CRC; equal lengths mean raw
CHUNK=4*1024*1024
MAX_IMAGE_RAW=64*1024**3
DEFAULT_LEVEL=13
MAX_WORKERS=4

def worker_count(workers=None):
    if workers is None:
        workers=os.environ.get('FMG_WORKERS')
        if workers is None:
            try: cpus=len(os.sched_getaffinity(0))
            except AttributeError: cpus=os.cpu_count() or 1
            workers=min(MAX_WORKERS,cpus)
    workers=int(workers)
    if not 1<=workers<=MAX_WORKERS:raise ValueError('workers must be 1..4')
    return workers

@contextmanager
def pool_for(workers):
    n=worker_count(workers)
    if n==1: yield None
    else:
        with ThreadPoolExecutor(max_workers=n,thread_name_prefix='fmg') as pool:
            yield pool

def ordered_map(pool,items,fn,limit):
    # Bounded in-flight queue; no unbounded executor.map buffer on Python 3.10.
    if pool is None:
        for item in items: yield fn(item)
        return
    pending=deque()
    try:
        for item in items:
            pending.append(pool.submit(fn,item))
            if len(pending)>=limit: yield pending.popleft().result()
        while pending: yield pending.popleft().result()
    finally:
        for future in pending: future.cancel()

# Combine verified block CRCs mathematically, avoiding a second full data scan.
# Fallback retains the old bytewise checksum on systems without this libz API.
try:
    _libz=C.CDLL(ctypes.util.find_library('z') or 'libz.dylib')
    _combine=_libz.crc32_combine
    _combine.argtypes=[C.c_ulong,C.c_ulong,C.c_long]
    _combine.restype=C.c_ulong
except (OSError,AttributeError): _combine=None


class Zstd:
    def __init__(self):
        name=ctypes.util.find_library('zstd')
        if not name: raise RuntimeError('native libzstd required for FMG v2')
        self.lib=C.CDLL(name)
        for n,args,ret in [('ZSTD_compressBound',[C.c_size_t],C.c_size_t),('ZSTD_compress',[C.c_void_p,C.c_size_t,C.c_void_p,C.c_size_t,C.c_int],C.c_size_t),('ZSTD_decompress',[C.c_void_p,C.c_size_t,C.c_void_p,C.c_size_t],C.c_size_t),('ZSTD_isError',[C.c_size_t],C.c_uint),('ZSTD_getErrorName',[C.c_size_t],C.c_char_p)]:
            fn=getattr(self.lib,n);fn.argtypes=args;fn.restype=ret
    def check(self,n):
        if self.lib.ZSTD_isError(n): raise ValueError(self.lib.ZSTD_getErrorName(n).decode())
        return n
    def compress(self,b,level):
        out=C.create_string_buffer(self.lib.ZSTD_compressBound(len(b)))
        n=self.check(self.lib.ZSTD_compress(out,len(out),b,len(b),level))
        return C.string_at(out,n) if n<len(b) else b
    def decompress(self,b,length):
        out=C.create_string_buffer(length)
        n=self.check(self.lib.ZSTD_decompress(out,length,b,len(b)))
        if n!=length: raise ValueError('incorrect decompressed length')
        # Return a view that owns the ctypes buffer, avoiding a 4 MiB copy.
        return memoryview(out).cast('B')
_zstd=None
def codec():
    global _zstd
    if _zstd is None: _zstd=Zstd()
    return _zstd
@dataclass(frozen=True)
class Entry:
    kind:int; mode:int; path:str; offset:int; length:int; crc:int; blocks:tuple

class V2Image:
    def __init__(self,path):
        self.path=pathlib.Path(path);self.f=self.path.open('rb');self._pool=None;self._workers=1
        try:
            magic,n,flags,ix,payload=HEADER.unpack(read_exact(self.f,HEADER.size))
            if magic==MAGIC and flags==0: self.chunk=CHUNK
            elif magic==MAGIC3 and flags in (23,24,25): self.chunk=1<<flags
            else: raise ValueError('invalid FMG magic or block size')
            if n>MAX_COUNT or ix>MAX_INDEX or HEADER.size+ix+payload!=os.fstat(self.f.fileno()).st_size: raise ValueError('invalid FMG header')
            self.base=HEADER.size+ix; buf=read_exact(self.f,ix);pos=end=total=0;last=b'';self.entries=[]
            for _ in range(n):
                if pos+RECORD.size>len(buf) or buf[pos+1:pos+4]!=b'\0'*3: raise ValueError('invalid record')
                kind,mode,plen,length,offset,crc,count=RECORD.unpack_from(buf,pos);pos+=RECORD.size
                if not 1<=plen<=MAX_PATH or pos+plen+count*BLOCK.size>len(buf): raise ValueError('invalid index bounds')
                raw=buf[pos:pos+plen];pos+=plen
                if raw<=last or kind not in (DIR,FILE,LINK) or mode&~0o777 or offset!=end or length>MAX_IMAGE_RAW-total or count!=(length+self.chunk-1)//self.chunk or (kind==DIR and (length or crc)) or (kind==LINK and not 1<=length<=MAX_PATH): raise ValueError('invalid record fields')
                last=raw;total+=length;blocks=[];remaining=length
                for _ in range(count):
                    r,s,c=BLOCK.unpack_from(buf,pos);pos+=BLOCK.size
                    if r!=min(self.chunk,remaining) or not 1<=s<=r or s>payload-end: raise ValueError('invalid block bounds')
                    blocks.append((end,r,s,c));end+=s;remaining-=r
                self.entries.append(Entry(kind,mode,raw.decode('utf-8'),offset,length,crc,tuple(blocks)))
            if pos!=len(buf) or end!=payload: raise ValueError('inconsistent image lengths')
            self.by_path={e.path:e for e in self.entries}
            if sum(e.length for e in self.entries if e.kind==LINK)>8*1024**2: raise ValueError('link data too large')
            self.links={e.path:self.read(e).decode() for e in self.entries if e.kind==LINK}
            validate_tree(self.entries,self.links)
        except BaseException:self.f.close();raise
    def __enter__(self):return self
    def __exit__(self,*a):self.close()
    def close(self):self.f.close()
    def _decode(self,b):
        offset,r,s,crc=b
        # Independent positional reads: safe to decode blocks concurrently.
        data=os.pread(self.f.fileno(),s,self.base+offset)
        if len(data)!=s:raise ValueError('truncated image')
        if s!=r:data=codec().decompress(data,r)
        if binascii.crc32(data)!=crc:raise ValueError('block CRC mismatch')
        return data,crc,r
    def block(self,b):
        return self._decode(b)[0]
    def stream(self,e,out=None,buffer=None,sequential=False):
        crc=0
        for data,block_crc,size in ordered_map(self._pool,e.blocks,self._decode,self._workers if self.chunk>CHUNK else self._workers*2):
            crc=_combine(crc,block_crc,size) if _combine is not None else binascii.crc32(data,crc)
            if out is not None:out.write(data)
        if crc!=e.crc:raise ValueError('file CRC mismatch: '+e.path)
    def read(self,e):
        if e.length>128*1024**2:raise ValueError('use streaming or read_range for large files')
        out=io.BytesIO();self.stream(e,out);return out.getvalue()
    def read_range(self,e,start,length):
        if e.kind!=FILE or not 0<=start<=e.length or not 0<=length<=min(64*1024**2,e.length-start):raise ValueError('invalid read range')
        if length==0:return b''
        if os.environ.get('FMG_NATIVE','1')!='0':
            import fmg_native
            native=fmg_native.load('fmg_range')
            if native is not None:
                return fmg_native.read_range(self,e,start,length,self.decode_workers(),native)
        first=start//self.chunk;last=(start+length-1)//self.chunk
        out=bytearray(length);written=0
        for i in range(first,last+1):
            block=self.block(e.blocks[i]);offset=max(0,start-i*self.chunk)
            size=min(len(block)-offset,length-written)
            out[written:written+size]=memoryview(block)[offset:offset+size];written+=size
        return bytes(out)
    @contextmanager
    def parallel(self,workers=None):
        if self._pool is not None:raise RuntimeError('image is already decoding')
        self._workers=worker_count(workers)
        # Resolve libzstd on the caller thread before any worker needs it.
        if any(s!=r for e in self.entries for _,r,s,_ in e.blocks):codec()
        try:
            with pool_for(self._workers) as self._pool:yield
        finally:self._pool=None;self._workers=1
    def decode_workers(self,workers=None):
        n=worker_count(workers)
        if workers is not None or os.environ.get('FMG_WORKERS') is not None:return n
        # Conservative default under Linux memory pressure; explicit workers override.
        from fmg_launch import memory_headroom
        available,reason=memory_headroom()
        if available is None:return min(n,2)
        if reason!='ok':return 1
        # Allow at most 1/4 of reported headroom for decoder scratch; reserve
        # room for the browser, filesystem cache and other running processes.
        return max(1,min(n,available//(8*self.chunk)))
    def verify(self,workers=None):
        workers=self.decode_workers(workers)
        if _combine is not None and os.environ.get('FMG_NATIVE','1')!='0':
            import fmg_native
            native=fmg_native.load('fmg_verify')
            if native is not None:return fmg_native.verify(self,workers,native,_combine)
        with self.parallel(workers):
            for e in self.entries:self.stream(e)
    def unpack(self,dest,workers=None):
        workers=self.decode_workers(workers)
        if _combine is not None and os.environ.get('FMG_NATIVE','1')!='0':
            import fmg_native
            native=fmg_native.load()
            if native is not None:
                return fmg_native.unpack(self,dest,worker_count(workers),native,_combine)
        with self.parallel(workers):v1.Image.unpack(self,dest)
    def audit(self,root):
        root=pathlib.Path(root)
        if not root.is_dir() or root.is_symlink():raise ValueError('invalid audit directory')
        seen=set()
        for directory,dirs,files in os.walk(root,followlinks=False):
            for name in dirs+files:seen.add((pathlib.Path(directory)/name).relative_to(root).as_posix())
        if seen!=set(self.by_path):raise ValueError('installed tree differs')
        for e in self.entries:
            p=root/e.path;mode=p.lstat().st_mode
            if e.kind==DIR:
                if not stat.S_ISDIR(mode) or stat.S_IMODE(mode)!=(e.mode&0o755|0o500):raise ValueError('directory mismatch: '+e.path)
            elif e.kind==LINK:
                if not stat.S_ISLNK(mode) or os.readlink(p)!=self.links[e.path]:raise ValueError('link mismatch: '+e.path)
            else:
                if not stat.S_ISREG(mode) or stat.S_IMODE(mode)!=(e.mode&0o755|0o400) or p.stat().st_size!=e.length:raise ValueError('file mismatch: '+e.path)
                crc=0
                with os.fdopen(os.open(p,os.O_RDONLY|os.O_NOFOLLOW),'rb') as f:
                    for b in e.blocks:
                        data=self.block(b);crc=binascii.crc32(data,crc)
                        if read_exact(f,len(data))!=data:raise ValueError('content mismatch: '+e.path)
                    if f.read(1) or crc!=e.crc:raise ValueError('file changed: '+e.path)

def Image(path):
    with open(path,'rb') as f:magic=f.read(8)
    if magic==v1.MAGIC:return v1.Image(path)
    if magic in (MAGIC,MAGIC3):return V2Image(path)
    raise ValueError('unknown FMG format')

def pack(source,dest,level=DEFAULT_LEVEL,workers=None,*,chunk_mib=4):
    if type(chunk_mib) is not int or chunk_mib not in CHUNK_OPTIONS:raise ValueError('block size must be 4, 8, 16 or 32 MiB')
    chunk=chunk_mib*1024**2
    if chunk_mib>4 and workers is None:workers=min(2,worker_count())
    if not 1<=level<=19:raise ValueError('compression level must be 1..19')
    workers=worker_count(workers); z=codec()
    def encode(raw):
        return z.compress(raw,level),binascii.crc32(raw),len(raw),raw if _combine is None else None
    source=pathlib.Path(source).resolve(strict=True);dest=pathlib.Path(dest).absolute()
    if not source.is_dir() or source==dest.resolve() or source in dest.resolve().parents:raise ValueError('invalid source or destination')
    if os.path.lexists(dest):raise FileExistsError(dest)
    paths=[]
    def walk(d):
        for p in d.iterdir():
            name=p.relative_to(source).as_posix();validate_path(name);s=p.lstat();target=None
            if stat.S_ISDIR(s.st_mode):kind=DIR;length=0
            elif stat.S_ISREG(s.st_mode):kind=FILE;length=s.st_size
            elif stat.S_ISLNK(s.st_mode):kind=LINK;target=os.readlink(p);length=len(target.encode())
            else:raise ValueError('unsupported file type: '+name)
            if kind==LINK and not 1<=length<=MAX_PATH:raise ValueError('invalid link length')
            paths.append((name,p,s,kind,length,target))
            if len(paths)>MAX_COUNT:raise ValueError('too many entries')
            if kind==DIR:walk(p)
    walk(source);paths.sort(key=lambda x:x[0].encode());ix=sum(RECORD.size+len(x[0].encode())+((x[4]+chunk-1)//chunk)*BLOCK.size for x in paths)
    if ix>MAX_INDEX or sum(x[4] for x in paths)>MAX_IMAGE_RAW:raise ValueError('image too large')
    entries=[];links={};end=0;dest.parent.mkdir(parents=True,exist_ok=True);fd,tmp=tempfile.mkstemp(prefix='.fmg-',dir=dest.parent)
    try:
        with os.fdopen(fd,'w+b') as out,pool_for(workers) as pool:
            out.seek(HEADER.size+ix)
            for name,p,s,kind,length,target in paths:
                blocks=[];start=end;crc=0;remaining=length
                if kind==FILE:inp=os.fdopen(os.open(p,os.O_RDONLY|os.O_NOFOLLOW),'rb')
                elif kind==LINK:links[name]=target;inp=io.BytesIO(target.encode())
                else:inp=io.BytesIO()
                with inp:
                    if kind==FILE and (not stat.S_ISREG(os.fstat(inp.fileno()).st_mode) or os.fstat(inp.fileno()).st_size!=length):raise ValueError('source changed')
                    def chunks():
                        left=length
                        while left:
                            raw=read_exact(inp,min(chunk,left));left-=len(raw);yield raw
                        if inp.read(1):raise ValueError('source grew')
                    for data,c,size,raw in ordered_map(pool,chunks(),encode,workers if chunk>CHUNK else workers*2):
                        crc=_combine(crc,c,size) if _combine is not None else binascii.crc32(raw,crc)
                        out.write(data);blocks.append((end,size,len(data),c));end+=len(data)
                entries.append(Entry(kind,stat.S_IMODE(s.st_mode)&0o777,name,start,length,crc,tuple(blocks)))
            validate_tree(entries,links)
            out.seek(0);out.write(HEADER.pack(MAGIC if chunk==CHUNK else MAGIC3,len(entries),0 if chunk==CHUNK else chunk.bit_length()-1,ix,end))
            for e in entries:
                raw=e.path.encode();out.write(RECORD.pack(e.kind,e.mode,len(raw),e.length,e.offset,e.crc,len(e.blocks)));out.write(raw)
                for _,r,s,c in e.blocks:out.write(BLOCK.pack(r,s,c))
            out.flush();os.fsync(out.fileno())
        os.link(tmp,dest)
    finally:os.unlink(tmp)

def main():
    p=argparse.ArgumentParser(description=__doc__);sub=p.add_subparsers(dest='op',required=True)
    q=sub.add_parser('pack');q.add_argument('source');q.add_argument('image');q.add_argument('--level',type=int);q.add_argument('--workers',type=int);q.add_argument('--legacy',action='store_true');q.add_argument('--compact',action='store_true',help='level 17, 16 MiB indexed blocks, v3 format');q.add_argument('--chunk-mib',type=int,choices=CHUNK_OPTIONS)
    for op in ('list','verify','unpack','cat','audit','range'):
        q=sub.add_parser(op);q.add_argument('image')
        if op in ('unpack','audit'):q.add_argument('destination')
        if op in ('unpack','verify'):q.add_argument('--workers',type=int)
        if op in ('cat','range'):q.add_argument('path')
        if op=='range':q.add_argument('offset',type=int);q.add_argument('length',type=int)
    a=p.parse_args()
    if a.op=='pack':
        if a.legacy:
            if a.compact or a.chunk_mib is not None or a.level is not None: p.error('legacy format is uncompressed')
            return v1.pack(a.source,a.image)
        return pack(a.source,a.image,a.level if a.level is not None else (COMPACT_LEVEL if a.compact else DEFAULT_LEVEL),a.workers,chunk_mib=a.chunk_mib if a.chunk_mib is not None else (COMPACT_CHUNK_MIB if a.compact else 4))
    with Image(a.image) as im:
        if a.op=='list':
            for e in im.entries:print(f'{e.kind}\t{e.length}\t{e.path}')
        elif a.op=='verify':
            (im.verify(a.workers) if isinstance(im,V2Image) else im.verify());print('FMG verified')
        elif a.op=='unpack':
            (im.unpack(a.destination,a.workers) if isinstance(im,V2Image) else im.unpack(a.destination))
        elif a.op=='audit':im.audit(a.destination);print('FMG audit passed')
        else:
            e=im.by_path[a.path]
            if e.kind!=FILE:raise ValueError('not regular file')
            if a.op=='range':
                if not isinstance(im,V2Image):raise ValueError('range requires FMG v2')
                sys.stdout.buffer.write(im.read_range(e,a.offset,a.length))
            else:im.stream(e,sys.stdout.buffer)
if __name__=='__main__':
    try:main()
    except (ValueError,OSError,KeyError,RuntimeError) as e:print('fmg:',e,file=sys.stderr);sys.exit(1)
