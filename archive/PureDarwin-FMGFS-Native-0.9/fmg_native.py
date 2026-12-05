"""Optional native extractor: validate in Python, decode/write with C workers."""
import ctypes as C, os, pathlib, shutil, tempfile

class Job(C.Structure):
    _fields_=[('src',C.c_uint64),('dst',C.c_uint64),('raw',C.c_uint32),('stored',C.c_uint32),('crc',C.c_uint32),('fd',C.c_int)]

LIB=pathlib.Path(__file__).resolve().with_name('libfmg_native.so')
def load():
    if not LIB.is_file(): return None
    try:
        fn=C.CDLL(str(LIB)).fmg_decode
        fn.argtypes=[C.c_int,C.POINTER(Job),C.c_size_t,C.c_uint,C.c_size_t];fn.restype=C.c_int
        return fn
    except (OSError,AttributeError):return None

ERRORS={1:'worker allocation or creation failed',2:'truncated image',3:'invalid compressed block',4:'block CRC mismatch',5:'output write failed',6:'invalid native job'}
def unpack(im,dest,workers,decode,combine):
    # Only called with fully validated entries, including symlinks. A combined
    # checksum over independently verified block CRCs also verifies file CRC.
    dest=pathlib.Path(dest)
    if os.path.lexists(dest):raise FileExistsError(dest)
    dest.parent.mkdir(parents=True,exist_ok=True)
    tmp=pathlib.Path(tempfile.mkdtemp(prefix='.fmg-',dir=dest.parent))
    try:
        files=[]
        for e in im.entries:
            if e.kind==1:(tmp/e.path).mkdir(mode=0o700)
            elif e.kind==2:files.append(e)
        # Cap open descriptors even for very large archives; load balance over
        # files as well as blocks. All tasks write disjoint ranges.
        for start in range(0,len(files),64):
            opened=[];jobs=[]
            try:
                for e in files[start:start+64]:
                    crc=0
                    for _,r,s,c in e.blocks:crc=combine(crc,c,r)
                    if crc!=e.crc:raise ValueError('file CRC mismatch: '+e.path)
                    fd=os.open(tmp/e.path,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW,0o600);opened.append((fd,e))
                    os.ftruncate(fd,e.length);pos=0
                    for off,r,s,c in e.blocks:
                        jobs.append(Job(im.base+off,pos,r,s,c,fd));pos+=r
                jobs.sort(key=lambda j:j.raw,reverse=True)
                if jobs:
                    error=decode(im.f.fileno(),(Job*len(jobs))(*jobs),len(jobs),workers,max(j.raw for j in jobs))
                    if error:raise ValueError('native extraction: '+ERRORS.get(error,str(error)))
                for fd,e in opened:os.fchmod(fd,e.mode&0o755|0o400)
            finally:
                for fd,e in opened:os.close(fd)
        for e in im.entries:
            if e.kind==3:(tmp/e.path).symlink_to(im.links[e.path])
        for e in reversed(im.entries):
            if e.kind==1:(tmp/e.path).chmod(e.mode&0o755|0o500)
        if os.path.lexists(dest):raise FileExistsError(dest)
        os.rename(tmp,dest)
    finally:
        if tmp.exists():
            for e in im.entries:
                if e.kind==1 and (tmp/e.path).is_dir():(tmp/e.path).chmod(0o700)
            shutil.rmtree(tmp)
