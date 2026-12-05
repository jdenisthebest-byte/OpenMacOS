"""Add a re-export after the existing load commands of this unsigned lab dylib.
Existing load-command ordinals, segment placement, code, and initializers remain intact.
"""
import hashlib, pathlib, struct, sys
src,dst=map(pathlib.Path,sys.argv[1:])
original=src.read_bytes()
b=bytearray(original)
magic,arch,_,filetype,ncmd,size,flags,_=struct.unpack_from('<8I',b)
assert (magic,arch,filetype)==(0xfeedfacf,0x01000007,6)
assert flags & 0x100000, 'Unexpected stock UserNotifications export flags'
assert hashlib.sha256(original).hexdigest() == 'f59b6eb80495625b05f32aae14b010b7ce326105837a095c9201771e2750ac50'
end=32+size
p=32
first=len(b)
seen=False
for _ in range(ncmd):
    cmd,sl=struct.unpack_from('<II',b,p)
    assert sl>=8 and p+sl<=end
    if cmd==0x1d:
        raise ValueError('Signed input is not supported')
    if cmd==0xd:
        idx=p+struct.unpack_from('<I',b,p+8)[0]
        assert b[idx:idx+len(b'/System/Library/Frameworks/UserNotifications.framework/Versions/A/UserNotifications\0')]==b'/System/Library/Frameworks/UserNotifications.framework/Versions/A/UserNotifications\0'
        seen=True
    if cmd==0x19:
        first=min(first,*[struct.unpack_from('<I',b,p+72+80*i+48)[0] or len(b)
                         for i in range(struct.unpack_from('<I',b,p+64)[0])] or [len(b)])
    p+=sl
assert p==end and seen
name=b'/usr/lib/libPDNotificationActions.dylib\0'
cmdsize=(24+len(name)+7)&~7
assert end+cmdsize<=first and not any(b[end:end+cmdsize])
b[end:end+cmdsize]=struct.pack('<6I',0x8000001f,cmdsize,24,0,0x10000,0x10000)+name.ljust(cmdsize-24,b'\0')
struct.pack_into('<III',b,16,ncmd+1,size+cmdsize,flags & ~0x100000)
assert b[first:]==original[first:], 'Code/data unexpectedly changed'
dst.write_bytes(b)
print('stock',hashlib.sha256(original).hexdigest(),'unchanged code/data after byte',first)
