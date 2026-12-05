#!/usr/bin/env python3
"""Change only the install-name field in the staged stock x86-64 Foundation image."""
import pathlib,struct,sys
base=bytearray(pathlib.Path(sys.argv[1]).read_bytes())
magic,cputype,_,filetype,ncmds,total,_,_=struct.unpack_from("<8I",base)
assert (magic,cputype,filetype)==(0xfeedfacf,0x01000007,6)
assert 32+total<=len(base)
off=32
found=0
for _ in range(ncmds):
    cmd,size=struct.unpack_from("<2I",base,off)
    assert size>=8 and off+size<=32+total
    if cmd==0xd:
        assert size>=24
        pos,=struct.unpack_from("<I",base,off+8)
        assert 24<=pos<size
        region=base[off+pos:off+size]
        old=region.split(b"\0",1)[0]
        assert old==b"/System/Library/Frameworks/Foundation.framework/Versions/C/Foundation"
        new=b"/usr/lib/libPDFoundationBase.dylib"
        assert len(new)<len(region)
        base[off+pos:off+size]=new.ljust(len(region),b"\0")
        found+=1
    assert cmd!=0x1d, "signed input not supported"
    off+=size
assert found==1 and off==32+total
pathlib.Path(sys.argv[2]).write_bytes(base)
